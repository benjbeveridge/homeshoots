defmodule HomeShoots.Pricing.Engine.AdjustmentEvaluator do
  @moduledoc """
  Evaluates which adjustments apply to a pricing request.
  Pure functions only - no side effects.
  """

  alias HomeShoots.Pricing.Engine.Types.{PricingRequest, Adjustment}

  @doc """
  Evaluates all adjustments and returns those that apply to the request.
  """
  @spec evaluate_adjustments([Adjustment.t()], PricingRequest.t()) :: [Adjustment.t()]
  def evaluate_adjustments(adjustments, %PricingRequest{} = request) do
    adjustments
    |> Enum.filter(&adjustment_applies?(&1, request))
    |> Enum.sort_by(& &1.priority)
  end

  @doc """
  Checks if a single adjustment applies to the request.
  """
  @spec adjustment_applies?(Adjustment.t(), PricingRequest.t()) :: boolean()
  def adjustment_applies?(%Adjustment{type: :lead_time} = adj, request) do
    evaluate_lead_time(adj, request)
  end

  def adjustment_applies?(%Adjustment{type: :flexibility} = adj, request) do
    evaluate_flexibility(adj, request)
  end

  def adjustment_applies?(%Adjustment{type: :territory_distance} = adj, request) do
    evaluate_territory_distance(adj, request)
  end

  def adjustment_applies?(%Adjustment{type: :routing_efficiency} = adj, request) do
    evaluate_routing_efficiency(adj, request)
  end

  def adjustment_applies?(%Adjustment{type: :profitability}, _request) do
    # Profitability adjustments are always evaluated (as a guardrail)
    true
  end

  def adjustment_applies?(%Adjustment{type: :promotional} = adj, request) do
    evaluate_promotional(adj, request)
  end

  def adjustment_applies?(%Adjustment{type: :custom} = adj, request) do
    evaluate_custom_conditions(adj.conditions, request)
  end

  def adjustment_applies?(_adjustment, _request), do: false

  # Lead time evaluation

  @doc """
  Evaluates lead time adjustments based on days between booking and shoot.
  """
  @spec evaluate_lead_time(Adjustment.t(), PricingRequest.t()) :: boolean()
  def evaluate_lead_time(%Adjustment{conditions: conditions}, %PricingRequest{} = request) do
    case {request.booking_date, request.shoot_date} do
      {nil, _} -> false
      {_, nil} -> false
      {booking, shoot} ->
        days_ahead = Date.diff(shoot, booking)
        min_days = get_condition(conditions, "min_days", 0)
        max_days = get_condition(conditions, "max_days", nil)

        days_ahead >= min_days and (is_nil(max_days) or days_ahead <= max_days)
    end
  end

  @doc """
  Calculates the number of days between booking and shoot date.
  """
  @spec days_until_shoot(PricingRequest.t()) :: integer() | nil
  def days_until_shoot(%PricingRequest{booking_date: nil}), do: nil
  def days_until_shoot(%PricingRequest{shoot_date: nil}), do: nil
  def days_until_shoot(%PricingRequest{booking_date: booking, shoot_date: shoot}) do
    Date.diff(shoot, booking)
  end

  # Flexibility evaluation

  @doc """
  Evaluates flexibility adjustments based on booking mode.
  """
  @spec evaluate_flexibility(Adjustment.t(), PricingRequest.t()) :: boolean()
  def evaluate_flexibility(%Adjustment{conditions: conditions}, %PricingRequest{} = request) do
    required_mode = get_condition(conditions, "booking_mode", nil)

    case {required_mode, request.booking_mode} do
      {nil, _} -> false
      {mode, mode} when is_atom(mode) -> true
      {mode, request_mode} when is_binary(mode) ->
        String.to_existing_atom(mode) == request_mode
      _ -> false
    end
  rescue
    ArgumentError -> false
  end

  # Territory distance evaluation

  @doc """
  Evaluates territory distance adjustments.
  """
  @spec evaluate_territory_distance(Adjustment.t(), PricingRequest.t()) :: boolean()
  def evaluate_territory_distance(%Adjustment{conditions: conditions}, %PricingRequest{} = request) do
    required_type = get_condition(conditions, "territory_type", nil)

    case {required_type, request.territory_type} do
      {nil, _} -> false
      {"extended", :extended} -> true
      {"far", :far} -> true
      {"remote", :remote} -> true
      {type, territory_type} when is_binary(type) ->
        String.to_existing_atom(type) == territory_type
      _ -> false
    end
  rescue
    ArgumentError -> false
  end

  # Routing efficiency evaluation

  @doc """
  Evaluates routing efficiency adjustments.
  """
  @spec evaluate_routing_efficiency(Adjustment.t(), PricingRequest.t()) :: boolean()
  def evaluate_routing_efficiency(%Adjustment{conditions: conditions}, %PricingRequest{} = request) do
    requires_adjacent = get_condition(conditions, "has_adjacent_shoot", false)
    max_travel = get_condition(conditions, "travel_time_minutes", %{}) |> get_condition("max", nil)

    adjacent_check = not requires_adjacent or request.has_adjacent_shoot

    travel_check =
      case {max_travel, request.travel_time_minutes} do
        {nil, _} -> true
        {_, nil} -> false
        {max, actual} -> actual <= max
      end

    adjacent_check and travel_check
  end

  # Promotional evaluation

  @doc """
  Evaluates promotional/coupon adjustments.
  """
  @spec evaluate_promotional(Adjustment.t(), PricingRequest.t()) :: boolean()
  def evaluate_promotional(%Adjustment{conditions: conditions}, %PricingRequest{} = request) do
    # Check date validity
    valid_from = get_condition(conditions, "valid_from", nil)
    valid_to = get_condition(conditions, "valid_to", nil)

    date_valid =
      case {valid_from, valid_to, request.booking_date} do
        {nil, nil, _} -> true
        {from, nil, date} -> Date.compare(date, parse_date(from)) != :lt
        {nil, to, date} -> Date.compare(date, parse_date(to)) != :gt
        {from, to, date} ->
          Date.compare(date, parse_date(from)) != :lt and
            Date.compare(date, parse_date(to)) != :gt
      end

    # Check territory if specified
    territory_ids = get_condition(conditions, "territory_ids", nil)

    territory_valid =
      case {territory_ids, request.territory_id} do
        {nil, _} -> true
        {ids, territory} when is_list(ids) -> territory in ids
        _ -> true
      end

    date_valid and territory_valid
  end

  # Custom condition evaluation

  @doc """
  Evaluates custom conditions map.
  """
  @spec evaluate_custom_conditions(map() | nil, PricingRequest.t()) :: boolean()
  def evaluate_custom_conditions(nil, _request), do: true
  def evaluate_custom_conditions(conditions, _request) when conditions == %{}, do: true

  def evaluate_custom_conditions(conditions, request) do
    Enum.all?(conditions, fn {key, expected} ->
      actual = Map.get(request, String.to_existing_atom(key), nil)
      actual == expected
    end)
  rescue
    ArgumentError -> false
  end

  # Helpers

  defp get_condition(nil, _key, default), do: default
  defp get_condition(conditions, key, default) when is_map(conditions) do
    Map.get(conditions, key, Map.get(conditions, to_string(key), default))
  end
  defp get_condition(_, _key, default), do: default

  defp parse_date(%Date{} = date), do: date
  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end
  defp parse_date(_), do: nil
end
