defmodule HomeShoots.Booking.PriceCalculator do
  @moduledoc """
  Calculates prices for bookings by coordinating between the database
  and the pricing engine.

  This module bridges the pure pricing engine with the application's
  data layer for pricing policies and adjustments.
  """

  alias HomeShoots.Repo
  alias HomeShoots.Pricing.{PricingPolicy, PricingAdjustment}
  alias HomeShoots.Catalog
  alias HomeShoots.Scheduling

  alias HomeShoots.Pricing.Engine.Pricer
  alias HomeShoots.Pricing.Engine.Types.{
    PricingRequest,
    PricingContext,
    PricingResult,
    Adjustment
  }

  import Ecto.Query

  @doc """
  Calculates the price for a booking.

  ## Parameters
    - `params` - Map with:
      - `:product_ids` - List of product IDs to include
      - `:add_on_ids` - List of add-on IDs to include
      - `:territory_id` - Territory ID (optional, for territory-based pricing)
      - `:booking_date` - Date the booking is made (defaults to today)
      - `:shoot_date` - Date of the shoot
      - `:booking_mode` - :specific_time, :time_of_day, :anytime, :anytime_after_date
      - `:photographer_id` - Photographer ID (for cost calculation)
      - `:travel_time_minutes` - Estimated travel time
      - `:has_adjacent_shoot` - Whether there's an adjacent shoot

  ## Returns
    - `{:ok, PricingResult.t()}` with complete pricing breakdown
    - `{:error, reason}` if price cannot be calculated
  """
  @spec calculate(map()) :: {:ok, PricingResult.t()} | {:error, term()}
  def calculate(params) do
    with {:ok, products} <- load_products(params[:product_ids] || []),
         {:ok, add_ons} <- load_add_ons(params[:add_on_ids] || []),
         {:ok, territory_type} <- get_territory_type(params[:territory_id]),
         {:ok, context} <- build_pricing_context(params) do
      base_price = calculate_base_price(products)

      request = %PricingRequest{
        base_price: base_price,
        booking_date: params[:booking_date] || Date.utc_today(),
        shoot_date: params[:shoot_date],
        territory_id: params[:territory_id],
        booking_mode: params[:booking_mode] || :specific_time,
        property_location: params[:property_location],
        photographer_id: params[:photographer_id],
        products: products,
        add_ons: add_ons,
        travel_time_minutes: params[:travel_time_minutes],
        has_adjacent_shoot: params[:has_adjacent_shoot] || false,
        territory_type: territory_type,
        current_time: DateTime.utc_now()
      }

      result = Pricer.calculate_price(request, context)
      {:ok, result}
    end
  end

  @doc """
  Previews pricing for different booking modes.
  Useful for showing users potential savings.
  """
  @spec compare_booking_modes(map()) :: {:ok, %{atom() => Decimal.t()}} | {:error, term()}
  def compare_booking_modes(params) do
    with {:ok, products} <- load_products(params[:product_ids] || []),
         {:ok, add_ons} <- load_add_ons(params[:add_on_ids] || []),
         {:ok, territory_type} <- get_territory_type(params[:territory_id]),
         {:ok, context} <- build_pricing_context(params) do
      base_price = calculate_base_price(products)

      request = %PricingRequest{
        base_price: base_price,
        booking_date: params[:booking_date] || Date.utc_today(),
        shoot_date: params[:shoot_date],
        territory_id: params[:territory_id],
        booking_mode: :specific_time,
        products: products,
        add_ons: add_ons,
        territory_type: territory_type
      }

      comparison = Pricer.compare_booking_modes(request, context)
      {:ok, comparison}
    end
  end

  @doc """
  Gets maximum potential savings for a booking.
  """
  @spec get_max_savings(map()) :: {:ok, Decimal.t()} | {:error, term()}
  def get_max_savings(params) do
    with {:ok, products} <- load_products(params[:product_ids] || []),
         {:ok, add_ons} <- load_add_ons(params[:add_on_ids] || []),
         {:ok, context} <- build_pricing_context(params) do
      base_price = calculate_base_price(products)

      request = %PricingRequest{
        base_price: base_price,
        booking_date: params[:booking_date] || Date.utc_today(),
        shoot_date: params[:shoot_date],
        booking_mode: params[:booking_mode] || :anytime_after_date,
        products: products,
        add_ons: add_ons
      }

      savings = Pricer.calculate_max_savings(request, context)
      {:ok, savings}
    end
  end

  @doc """
  Calculates price for a specific slot.
  Adds slot-specific factors like travel time.
  """
  @spec calculate_for_slot(map(), map()) :: {:ok, PricingResult.t()} | {:error, term()}
  def calculate_for_slot(booking_params, slot) do
    params = Map.merge(booking_params, %{
      photographer_id: slot.photographer_id,
      shoot_date: slot.date,
      # Extract travel info from slot ranking factors if available
      travel_time_minutes: get_in(slot.ranking_factors, [:travel_efficiency]) && 20,
      has_adjacent_shoot: get_in(slot.ranking_factors, [:gap_utilization]) > 0.7
    })

    calculate(params)
  end

  # Private functions

  defp load_products([]), do: {:ok, []}
  defp load_products(product_ids) do
    products =
      Catalog.Product
      |> where([p], p.id in ^product_ids)
      |> where([p], p.active == true)
      |> Repo.all()

    if length(products) == length(product_ids) do
      {:ok, Enum.map(products, &product_to_map/1)}
    else
      {:error, :invalid_product}
    end
  end

  defp load_add_ons([]), do: {:ok, []}
  defp load_add_ons(add_on_ids) do
    add_ons =
      Catalog.AddOn
      |> where([a], a.id in ^add_on_ids)
      |> where([a], a.active == true)
      |> Repo.all()

    if length(add_ons) == length(add_on_ids) do
      {:ok, Enum.map(add_ons, &add_on_to_map/1)}
    else
      {:error, :invalid_add_on}
    end
  end

  defp product_to_map(product) do
    %{
      id: product.id,
      name: product.name,
      price: product.base_price,
      base_price: product.base_price,
      duration_minutes: product.duration_minutes
    }
  end

  defp add_on_to_map(add_on) do
    %{
      id: add_on.id,
      name: add_on.name,
      price: add_on.price,
      additional_duration: add_on.additional_duration
    }
  end

  defp calculate_base_price([]), do: Decimal.new(0)
  defp calculate_base_price(products) do
    Enum.reduce(products, Decimal.new(0), fn product, acc ->
      Decimal.add(acc, product.base_price || product.price)
    end)
  end

  defp get_territory_type(nil), do: {:ok, :standard}
  defp get_territory_type(territory_id) do
    case Scheduling.get_territory_by_id(territory_id) do
      nil ->
        {:ok, :standard}

      territory ->
        type = cond do
          territory.is_remote -> :remote
          territory.is_far_territory -> :far
          territory.is_extended -> :extended
          true -> :standard
        end
        {:ok, type}
    end
  end

  defp build_pricing_context(params) do
    # Load active pricing adjustments
    adjustments = load_active_adjustments(params[:territory_id])

    # Get photographer costs if available
    photographer_costs =
      if params[:photographer_id] do
        load_photographer_costs(params[:photographer_id])
      else
        default_photographer_costs()
      end

    {:ok, %PricingContext{
      adjustments: adjustments,
      minimum_margin_percent: 25,
      photographer_costs: photographer_costs,
      current_time: DateTime.utc_now()
    }}
  end

  defp load_active_adjustments(territory_id) do
    today = Date.utc_today()

    query =
      from a in PricingAdjustment,
        join: p in PricingPolicy, on: a.policy_id == p.id,
        where: p.active == true,
        where: a.active == true,
        where: p.effective_from <= ^today,
        where: is_nil(p.effective_to) or p.effective_to >= ^today,
        order_by: [asc: a.priority]

    # Optionally filter by territory
    query =
      if territory_id do
        where(query, [a, p], is_nil(p.territory_id) or p.territory_id == ^territory_id)
      else
        where(query, [a, p], is_nil(p.territory_id))
      end

    query
    |> Repo.all()
    |> Enum.map(&adjustment_to_struct/1)
  end

  defp adjustment_to_struct(record) do
    %Adjustment{
      name: record.name,
      type: parse_type(record.adjustment_type),
      modifier_type: parse_modifier_type(record.modifier_type),
      modifier_value: record.modifier_value,
      description: record.description,
      conditions: record.conditions || %{},
      priority: record.priority || 0,
      stackable: record.stackable
    }
  end

  defp parse_type("lead_time"), do: :lead_time
  defp parse_type("flexibility"), do: :flexibility
  defp parse_type("territory_distance"), do: :territory_distance
  defp parse_type("routing_efficiency"), do: :routing_efficiency
  defp parse_type("profitability"), do: :profitability
  defp parse_type("promotional"), do: :promotional
  defp parse_type(_), do: :custom

  defp parse_modifier_type("flat"), do: :flat
  defp parse_modifier_type("percent"), do: :percent
  defp parse_modifier_type(_), do: :flat

  defp load_photographer_costs(photographer_id) do
    case Repo.get(HomeShoots.Accounts.Photographer, photographer_id) do
      nil ->
        default_photographer_costs()

      photographer ->
        %{
          hourly_rate: photographer.hourly_rate,
          per_mile_rate: photographer.per_mile_rate
        }
    end
  end

  defp default_photographer_costs do
    %{
      hourly_rate: Decimal.new("25.00"),
      per_mile_rate: Decimal.new("0.58")
    }
  end
end
