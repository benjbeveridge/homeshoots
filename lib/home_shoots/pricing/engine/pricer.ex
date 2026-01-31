defmodule HomeShoots.Pricing.Engine.Pricer do
  @moduledoc """
  Main entry point for the pricing engine.
  Orchestrates price calculation with all adjustments.

  This module provides pure functions that take all required data as input
  and return pricing results without side effects.

  ## Usage

      # Build the request
      request = %PricingRequest{
        base_price: Decimal.new("199.00"),
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-15],
        booking_mode: :anytime,
        territory_type: :standard
      }

      # Build context with adjustments
      context = %PricingContext{
        adjustments: [
          %Adjustment{
            name: "Early Bird",
            type: :lead_time,
            modifier_type: :flat,
            modifier_value: Decimal.new("-25.00"),
            conditions: %{"min_days" => 14}
          }
        ],
        minimum_margin_percent: 25
      }

      # Calculate price
      result = Pricer.calculate_price(request, context)

  """

  alias HomeShoots.Pricing.Engine.Types.{
    PricingRequest,
    Adjustment,
    PricingResult,
    PricingContext
  }

  alias HomeShoots.Pricing.Engine.{Calculator, AdjustmentEvaluator}

  @doc """
  Calculates the complete price for a request.
  Returns a PricingResult with full breakdown.
  """
  @spec calculate_price(PricingRequest.t(), PricingContext.t()) :: PricingResult.t()
  def calculate_price(%PricingRequest{} = request, %PricingContext{} = context) do
    Calculator.calculate(request, context)
  end

  @doc """
  Previews which adjustments would apply without calculating final price.
  Useful for showing potential savings to users.
  """
  @spec preview_adjustments(PricingRequest.t(), PricingContext.t()) :: [Adjustment.t()]
  def preview_adjustments(%PricingRequest{} = request, %PricingContext{} = context) do
    AdjustmentEvaluator.evaluate_adjustments(context.adjustments, request)
  end

  @doc """
  Calculates the maximum potential savings for a request.
  Returns the sum of all discount adjustments that could apply.
  """
  @spec calculate_max_savings(PricingRequest.t(), PricingContext.t()) :: Decimal.t()
  def calculate_max_savings(%PricingRequest{} = request, %PricingContext{} = context) do
    context.adjustments
    |> AdjustmentEvaluator.evaluate_adjustments(request)
    |> Enum.filter(&is_discount?/1)
    |> Enum.reduce(Decimal.new(0), fn adj, acc ->
      case adj.modifier_type do
        :flat ->
          # Flat discounts are negative values
          Decimal.add(acc, Decimal.abs(adj.modifier_value))

        :percent ->
          # Calculate percent of base price
          discount = Decimal.mult(
            request.base_price,
            Decimal.div(Decimal.abs(adj.modifier_value), Decimal.new(100))
          )
          Decimal.add(acc, discount)
      end
    end)
  end

  @doc """
  Compares prices for different booking modes.
  Returns a map of booking_mode => price for comparison.
  """
  @spec compare_booking_modes(PricingRequest.t(), PricingContext.t()) :: %{atom() => Decimal.t()}
  def compare_booking_modes(%PricingRequest{} = request, %PricingContext{} = context) do
    booking_modes = [:specific_time, :time_of_day, :anytime, :anytime_after_date]

    Enum.map(booking_modes, fn mode ->
      modified_request = %{request | booking_mode: mode}
      result = calculate_price(modified_request, context)
      {mode, result.final_price}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Calculates price for multiple lead times.
  Returns a map of days_ahead => price for comparison.
  """
  @spec compare_lead_times(PricingRequest.t(), PricingContext.t(), [integer()]) ::
          %{integer() => Decimal.t()}
  def compare_lead_times(%PricingRequest{} = request, %PricingContext{} = context, days_list) do
    Enum.map(days_list, fn days ->
      shoot_date = Date.add(request.booking_date, days)
      modified_request = %{request | shoot_date: shoot_date}
      result = calculate_price(modified_request, context)
      {days, result.final_price}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Builds a standard set of adjustments from database records.
  Converts PricingAdjustment schemas to Adjustment structs.
  """
  @spec build_adjustments_from_records([map()]) :: [Adjustment.t()]
  def build_adjustments_from_records(records) when is_list(records) do
    Enum.map(records, &record_to_adjustment/1)
  end

  @doc """
  Builds a pricing request from order/booking data.
  """
  @spec build_request(map()) :: PricingRequest.t()
  def build_request(params) do
    %PricingRequest{
      base_price: get_decimal(params, :base_price, "0"),
      booking_date: Map.get(params, :booking_date, Date.utc_today()),
      shoot_date: Map.get(params, :shoot_date),
      territory_id: Map.get(params, :territory_id),
      booking_mode: Map.get(params, :booking_mode, :specific_time),
      property_location: Map.get(params, :property_location),
      photographer_id: Map.get(params, :photographer_id),
      products: Map.get(params, :products, []),
      add_ons: Map.get(params, :add_ons, []),
      travel_time_minutes: Map.get(params, :travel_time_minutes),
      has_adjacent_shoot: Map.get(params, :has_adjacent_shoot, false),
      territory_type: Map.get(params, :territory_type, :standard),
      current_time: Map.get(params, :current_time)
    }
  end

  @doc """
  Formats a price result for display.
  Returns a map with formatted strings.
  """
  @spec format_result(PricingResult.t()) :: map()
  def format_result(%PricingResult{} = result) do
    %{
      base_price: format_currency(result.base_price),
      subtotal: format_currency(result.subtotal),
      adjustments_total: format_currency(result.adjustments_total),
      final_price: format_currency(result.final_price),
      savings: format_currency(Decimal.negate(result.adjustments_total)),
      applied_adjustments:
        Enum.map(result.applied_adjustments, fn adj ->
          %{
            name: adj.name,
            amount: format_currency(adj.amount || Decimal.new(0)),
            type: adj.type
          }
        end)
    }
  end

  # Private helpers

  defp is_discount?(%Adjustment{modifier_value: value}) do
    Decimal.compare(value, Decimal.new(0)) == :lt
  end

  defp record_to_adjustment(record) do
    %Adjustment{
      name: Map.get(record, :name, ""),
      type: parse_adjustment_type(Map.get(record, :adjustment_type)),
      modifier_type: parse_modifier_type(Map.get(record, :modifier_type)),
      modifier_value: get_decimal(record, :modifier_value, "0"),
      description: Map.get(record, :description),
      conditions: Map.get(record, :conditions, %{}),
      priority: Map.get(record, :priority, 0),
      stackable: Map.get(record, :stackable, true)
    }
  end

  defp parse_adjustment_type("lead_time"), do: :lead_time
  defp parse_adjustment_type("flexibility"), do: :flexibility
  defp parse_adjustment_type("territory_distance"), do: :territory_distance
  defp parse_adjustment_type("routing_efficiency"), do: :routing_efficiency
  defp parse_adjustment_type("profitability"), do: :profitability
  defp parse_adjustment_type("promotional"), do: :promotional
  defp parse_adjustment_type(type) when is_atom(type), do: type
  defp parse_adjustment_type(_), do: :custom

  defp parse_modifier_type("flat"), do: :flat
  defp parse_modifier_type("percent"), do: :percent
  defp parse_modifier_type(type) when is_atom(type), do: type
  defp parse_modifier_type(_), do: :flat

  defp get_decimal(map, key, default) do
    case Map.get(map, key) do
      nil -> Decimal.new(default)
      %Decimal{} = d -> d
      value when is_binary(value) -> Decimal.new(value)
      value when is_number(value) -> Decimal.new(value)
      _ -> Decimal.new(default)
    end
  end

  defp format_currency(%Decimal{} = amount) do
    # Format as currency string
    sign = if Decimal.compare(amount, Decimal.new(0)) == :lt, do: "-", else: ""
    abs_amount = Decimal.abs(amount)
    formatted = Decimal.round(abs_amount, 2) |> Decimal.to_string()

    # Ensure two decimal places
    formatted =
      case String.split(formatted, ".") do
        [whole] -> "#{whole}.00"
        [whole, decimals] when byte_size(decimals) == 1 -> "#{whole}.#{decimals}0"
        _ -> formatted
      end

    "#{sign}$#{formatted}"
  end
end
