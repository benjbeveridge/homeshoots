defmodule HomeShoots.Pricing.Engine.Calculator do
  @moduledoc """
  Core pricing calculator that applies adjustments and computes final prices.
  Pure functions only - no side effects.
  """

  alias HomeShoots.Pricing.Engine.Types.{PricingRequest, Adjustment, PricingResult, PricingContext}
  alias HomeShoots.Pricing.Engine.AdjustmentEvaluator

  @doc """
  Calculates the final price for a request.
  Returns a PricingResult with full breakdown.
  """
  @spec calculate(PricingRequest.t(), PricingContext.t()) :: PricingResult.t()
  def calculate(%PricingRequest{} = request, %PricingContext{} = context) do
    # base_price is the sum of product prices (passed in from the caller)
    # Add only add-on prices to get subtotal (products are already in base_price)
    base_price = request.base_price
    add_ons_total = sum_prices(request.add_ons)
    subtotal = Decimal.add(base_price, add_ons_total)

    # Evaluate which adjustments apply
    applicable_adjustments = AdjustmentEvaluator.evaluate_adjustments(context.adjustments, request)

    # Separate profitability adjustment (applied last as guardrail)
    {regular_adjustments, profitability_adjustments} =
      Enum.split_with(applicable_adjustments, fn adj -> adj.type != :profitability end)

    # Apply regular adjustments
    {adjusted_price, applied, skipped} =
      apply_adjustments(subtotal, regular_adjustments)

    # Calculate adjustments total
    adjustments_total = Decimal.sub(adjusted_price, subtotal)

    # Apply profitability guardrail
    {final_price, profitability_check} =
      apply_profitability_guardrail(
        adjusted_price,
        request,
        context,
        profitability_adjustments
      )

    %PricingResult{
      base_price: base_price,
      subtotal: subtotal,
      adjustments_total: adjustments_total,
      final_price: final_price,
      applied_adjustments: applied,
      skipped_adjustments: skipped,
      profitability_check: profitability_check,
      breakdown: build_breakdown(base_price, add_ons_total, applied)
    }
  end

  @doc """
  Applies a list of adjustments to a price.
  Returns {final_price, applied_adjustments, skipped_adjustments}.
  """
  @spec apply_adjustments(Decimal.t(), [Adjustment.t()]) ::
          {Decimal.t(), [Adjustment.t()], [Adjustment.t()]}
  def apply_adjustments(price, adjustments) do
    # Group by type for non-stackable handling
    grouped = Enum.group_by(adjustments, & &1.type)

    {final_price, applied, skipped} =
      Enum.reduce(grouped, {price, [], []}, fn {_type, type_adjustments}, {acc_price, acc_applied, acc_skipped} ->
        # For non-stackable adjustments of the same type, only apply the best one
        {stackable, non_stackable} = Enum.split_with(type_adjustments, & &1.stackable)

        # Apply all stackable adjustments
        {price_after_stackable, stackable_applied} =
          Enum.reduce(stackable, {acc_price, []}, fn adj, {p, applied_list} ->
            {new_price, applied_adj} = apply_single_adjustment(p, adj)
            {new_price, [applied_adj | applied_list]}
          end)

        # For non-stackable, pick the best one (largest absolute value)
        {price_after_non_stackable, non_stackable_applied, non_stackable_skipped} =
          case non_stackable do
            [] ->
              {price_after_stackable, [], []}

            [single] ->
              {new_price, applied_adj} = apply_single_adjustment(price_after_stackable, single)
              {new_price, [applied_adj], []}

            multiple ->
              # Sort by absolute modifier value and pick the best
              sorted = Enum.sort_by(multiple, fn adj ->
                Decimal.abs(adj.modifier_value)
              end, {:desc, Decimal})

              [best | rest] = sorted
              {new_price, applied_adj} = apply_single_adjustment(price_after_stackable, best)

              skipped_adjs = Enum.map(rest, &%{&1 | applied: false})
              {new_price, [applied_adj], skipped_adjs}
          end

        {
          price_after_non_stackable,
          acc_applied ++ Enum.reverse(stackable_applied) ++ non_stackable_applied,
          acc_skipped ++ non_stackable_skipped
        }
      end)

    {final_price, applied, skipped}
  end

  @doc """
  Applies a single adjustment to a price.
  Returns {new_price, adjustment_with_amount}.
  """
  @spec apply_single_adjustment(Decimal.t(), Adjustment.t()) :: {Decimal.t(), Adjustment.t()}
  def apply_single_adjustment(price, %Adjustment{modifier_type: :flat} = adj) do
    amount = adj.modifier_value
    new_price = Decimal.add(price, amount)
    {new_price, %{adj | applied: true, amount: amount}}
  end

  def apply_single_adjustment(price, %Adjustment{modifier_type: :percent} = adj) do
    # Percent is stored as the actual percentage (e.g., -10 for 10% discount)
    amount = Decimal.mult(price, Decimal.div(adj.modifier_value, Decimal.new(100)))
    new_price = Decimal.add(price, amount)
    {new_price, %{adj | applied: true, amount: amount}}
  end

  @doc """
  Calculates the cost for a shoot (photographer pay + mileage).
  """
  @spec calculate_cost(PricingRequest.t(), PricingContext.t()) :: Decimal.t()
  def calculate_cost(%PricingRequest{} = request, %PricingContext{} = context) do
    photographer_costs = context.photographer_costs

    # Get photographer's rates
    hourly_rate = Map.get(photographer_costs, :hourly_rate, Decimal.new("25.00"))
    per_mile_rate = Map.get(photographer_costs, :per_mile_rate, Decimal.new("0.58"))

    # Calculate time cost (estimate from products)
    total_minutes = calculate_total_duration(request.products)
    hours = Decimal.div(Decimal.new(total_minutes), Decimal.new(60))
    time_cost = Decimal.mult(hours, hourly_rate)

    # Calculate mileage cost
    travel_minutes = request.travel_time_minutes || 0
    # Rough estimate: 1 mile per 2 minutes of travel
    estimated_miles = div(travel_minutes, 2)
    mileage_cost = Decimal.mult(Decimal.new(estimated_miles), per_mile_rate)

    Decimal.add(time_cost, mileage_cost)
  end

  @doc """
  Calculates profit margin as a percentage.
  """
  @spec calculate_margin(Decimal.t(), Decimal.t()) :: Decimal.t()
  def calculate_margin(price, cost) do
    if Decimal.compare(price, Decimal.new(0)) == :gt do
      profit = Decimal.sub(price, cost)
      Decimal.mult(Decimal.div(profit, price), Decimal.new(100))
    else
      Decimal.new(0)
    end
  end

  # Private functions

  defp apply_profitability_guardrail(price, request, context, _profitability_adjustments) do
    cost = calculate_cost(request, context)
    margin = calculate_margin(price, cost)
    minimum_margin = Decimal.new(context.minimum_margin_percent)

    profitability_check = %{
      cost: cost,
      margin_percent: margin,
      minimum_margin_percent: minimum_margin,
      passes: Decimal.compare(margin, minimum_margin) != :lt
    }

    if profitability_check.passes do
      {price, profitability_check}
    else
      # Calculate minimum price to achieve target margin
      # min_price = cost / (1 - margin_rate)
      margin_rate = Decimal.div(minimum_margin, Decimal.new(100))
      divisor = Decimal.sub(Decimal.new(1), margin_rate)
      minimum_price = Decimal.div(cost, divisor)

      # Use the higher of current price or minimum price
      final_price =
        if Decimal.compare(price, minimum_price) == :lt do
          Decimal.round(minimum_price, 2)
        else
          price
        end

      updated_check = Map.merge(profitability_check, %{
        adjusted_price: final_price,
        original_price: price,
        price_increased: Decimal.compare(final_price, price) == :gt
      })

      {final_price, updated_check}
    end
  end

  defp sum_prices(items) when is_list(items) do
    Enum.reduce(items, Decimal.new(0), fn item, acc ->
      price = get_price(item)
      Decimal.add(acc, price)
    end)
  end

  defp get_price(%{price: price}) when is_struct(price, Decimal), do: price
  defp get_price(%{price: price}) when is_binary(price), do: Decimal.new(price)
  defp get_price(%{price: price}) when is_number(price), do: Decimal.new(price)
  defp get_price(%{base_price: price}) when is_struct(price, Decimal), do: price
  defp get_price(%{base_price: price}) when is_binary(price), do: Decimal.new(price)
  defp get_price(%{base_price: price}) when is_number(price), do: Decimal.new(price)
  defp get_price(_), do: Decimal.new(0)

  defp calculate_total_duration(products) when is_list(products) do
    Enum.reduce(products, 0, fn product, acc ->
      duration = Map.get(product, :duration_minutes, 0)
      acc + duration
    end)
  end

  defp build_breakdown(base_price, add_ons_total, applied_adjustments) do
    adjustments_by_type =
      applied_adjustments
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, adjs} ->
        total = Enum.reduce(adjs, Decimal.new(0), fn adj, acc ->
          Decimal.add(acc, adj.amount || Decimal.new(0))
        end)
        {type, %{adjustments: adjs, total: total}}
      end)
      |> Enum.into(%{})

    %{
      base_price: base_price,
      add_ons_total: add_ons_total,
      adjustments_by_type: adjustments_by_type
    }
  end
end
