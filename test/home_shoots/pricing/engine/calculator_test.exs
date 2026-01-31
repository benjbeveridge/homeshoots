defmodule HomeShoots.Pricing.Engine.CalculatorTest do
  use ExUnit.Case, async: true

  alias HomeShoots.Pricing.Engine.Calculator
  alias HomeShoots.Pricing.Engine.Types.{PricingRequest, Adjustment, PricingContext, PricingResult}

  describe "calculate/2" do
    test "calculates base price with no adjustments" do
      request = build_request(base_price: Decimal.new("199.00"))
      context = build_context(adjustments: [])

      result = Calculator.calculate(request, context)

      assert Decimal.equal?(result.base_price, Decimal.new("199.00"))
      assert Decimal.equal?(result.final_price, Decimal.new("199.00"))
      assert Enum.empty?(result.applied_adjustments)
    end

    test "applies flat discount adjustment" do
      request = build_request(
        base_price: Decimal.new("199.00"),
        booking_mode: :anytime
      )

      context = build_context(
        adjustments: [
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"},
            modifier_type: :flat,
            modifier_value: Decimal.new("-25.00")
          )
        ]
      )

      result = Calculator.calculate(request, context)

      assert Decimal.equal?(result.final_price, Decimal.new("174.00"))
      assert length(result.applied_adjustments) == 1
    end

    test "applies percent discount adjustment" do
      request = build_request(
        base_price: Decimal.new("200.00"),
        booking_mode: :anytime
      )

      context = build_context(
        adjustments: [
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"},
            modifier_type: :percent,
            modifier_value: Decimal.new("-10")  # 10% discount
          )
        ]
      )

      result = Calculator.calculate(request, context)

      assert Decimal.equal?(result.final_price, Decimal.new("180.00"))
    end

    test "applies fee (positive adjustment)" do
      request = build_request(
        base_price: Decimal.new("199.00"),
        territory_type: :far
      )

      context = build_context(
        adjustments: [
          build_adjustment(:territory_distance, %{"territory_type" => "far"},
            modifier_type: :flat,
            modifier_value: Decimal.new("50.00")  # $50 fee
          )
        ]
      )

      result = Calculator.calculate(request, context)

      assert Decimal.equal?(result.final_price, Decimal.new("249.00"))
    end

    test "stacks multiple adjustments" do
      request = build_request(
        base_price: Decimal.new("199.00"),
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-15],
        booking_mode: :anytime
      )

      context = build_context(
        adjustments: [
          build_adjustment(:lead_time, %{"min_days" => 14},
            modifier_value: Decimal.new("-25.00"),
            name: "Early Bird"
          ),
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"},
            modifier_value: Decimal.new("-25.00"),
            name: "Flexible Discount"
          )
        ]
      )

      result = Calculator.calculate(request, context)

      # 199 - 25 - 25 = 149
      assert Decimal.equal?(result.final_price, Decimal.new("149.00"))
      assert length(result.applied_adjustments) == 2
    end

    test "includes add-ons in subtotal (products already in base_price)" do
      # base_price represents the sum of product prices
      # add_ons are added on top of base_price
      request = build_request(
        base_price: Decimal.new("298.00"),  # Sum of products: 199 + 99
        products: [
          %{price: Decimal.new("199.00")},
          %{price: Decimal.new("99.00")}
        ],
        add_ons: [
          %{price: Decimal.new("75.00")},
          %{price: Decimal.new("49.00")}
        ]
      )

      context = build_context(adjustments: [])

      result = Calculator.calculate(request, context)

      # 298 (base/products) + 75 + 49 (add-ons) = 422
      assert Decimal.equal?(result.subtotal, Decimal.new("422.00"))
      assert Decimal.equal?(result.final_price, Decimal.new("422.00"))
    end

    test "calculates adjustments total" do
      request = build_request(
        base_price: Decimal.new("199.00"),
        booking_mode: :anytime
      )

      context = build_context(
        adjustments: [
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"},
            modifier_value: Decimal.new("-35.00")
          )
        ]
      )

      result = Calculator.calculate(request, context)

      assert Decimal.equal?(result.adjustments_total, Decimal.new("-35.00"))
    end

    test "builds price breakdown" do
      request = build_request(
        base_price: Decimal.new("199.00"),
        booking_mode: :anytime
      )

      context = build_context(
        adjustments: [
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"},
            modifier_value: Decimal.new("-25.00")
          )
        ]
      )

      result = Calculator.calculate(request, context)

      assert Map.has_key?(result.breakdown, :base_price)
      assert Map.has_key?(result.breakdown, :adjustments_by_type)
    end
  end

  describe "apply_adjustments/2" do
    test "applies all stackable adjustments" do
      adjustments = [
        build_adjustment(:lead_time, %{}, modifier_value: Decimal.new("-10.00"), stackable: true),
        build_adjustment(:lead_time, %{}, modifier_value: Decimal.new("-15.00"), stackable: true)
      ]

      {final_price, applied, skipped} =
        Calculator.apply_adjustments(Decimal.new("100.00"), adjustments)

      assert Decimal.equal?(final_price, Decimal.new("75.00"))
      assert length(applied) == 2
      assert Enum.empty?(skipped)
    end

    test "only applies best non-stackable adjustment of same type" do
      adjustments = [
        build_adjustment(:lead_time, %{}, modifier_value: Decimal.new("-10.00"), stackable: false, name: "Small"),
        build_adjustment(:lead_time, %{}, modifier_value: Decimal.new("-25.00"), stackable: false, name: "Large")
      ]

      {final_price, applied, skipped} =
        Calculator.apply_adjustments(Decimal.new("100.00"), adjustments)

      # Should apply the -25 discount (larger absolute value)
      assert Decimal.equal?(final_price, Decimal.new("75.00"))
      assert length(applied) == 1
      assert hd(applied).name == "Large"
      assert length(skipped) == 1
      assert hd(skipped).name == "Small"
    end
  end

  describe "apply_single_adjustment/2" do
    test "applies flat adjustment correctly" do
      adj = build_adjustment(:lead_time, %{},
        modifier_type: :flat,
        modifier_value: Decimal.new("-25.00")
      )

      {new_price, applied_adj} = Calculator.apply_single_adjustment(Decimal.new("100.00"), adj)

      assert Decimal.equal?(new_price, Decimal.new("75.00"))
      assert applied_adj.applied == true
      assert Decimal.equal?(applied_adj.amount, Decimal.new("-25.00"))
    end

    test "applies percent adjustment correctly" do
      adj = build_adjustment(:lead_time, %{},
        modifier_type: :percent,
        modifier_value: Decimal.new("-20")  # 20% discount
      )

      {new_price, applied_adj} = Calculator.apply_single_adjustment(Decimal.new("100.00"), adj)

      assert Decimal.equal?(new_price, Decimal.new("80.00"))
      assert applied_adj.applied == true
      assert Decimal.equal?(applied_adj.amount, Decimal.new("-20.00"))
    end
  end

  describe "calculate_margin/2" do
    test "calculates correct margin percentage" do
      # Price: $100, Cost: $60 -> Profit: $40 -> Margin: 40%
      margin = Calculator.calculate_margin(Decimal.new("100.00"), Decimal.new("60.00"))

      assert Decimal.equal?(margin, Decimal.new("40"))
    end

    test "returns zero for zero price" do
      margin = Calculator.calculate_margin(Decimal.new("0"), Decimal.new("50.00"))

      assert Decimal.equal?(margin, Decimal.new("0"))
    end
  end

  describe "profitability guardrail" do
    test "enforces minimum margin when price too low" do
      request = build_request(
        base_price: Decimal.new("50.00"),  # Very low price
        products: [%{duration_minutes: 60}],
        travel_time_minutes: 30
      )

      context = build_context(
        adjustments: [
          build_adjustment(:flexibility, %{"booking_mode" => "specific_time"},
            modifier_value: Decimal.new("-20.00")
          )
        ],
        minimum_margin_percent: 25,
        photographer_costs: %{
          hourly_rate: Decimal.new("30.00"),
          per_mile_rate: Decimal.new("0.58")
        }
      )

      result = Calculator.calculate(request, context)

      # Final price should be increased to maintain margin
      assert result.profitability_check != nil
      assert result.profitability_check.minimum_margin_percent == Decimal.new(25)
    end

    test "does not increase price when margin is acceptable" do
      request = build_request(
        base_price: Decimal.new("199.00"),
        products: [%{duration_minutes: 60}]
      )

      context = build_context(
        adjustments: [],
        minimum_margin_percent: 25,
        photographer_costs: %{
          hourly_rate: Decimal.new("25.00"),
          per_mile_rate: Decimal.new("0.58")
        }
      )

      result = Calculator.calculate(request, context)

      assert result.profitability_check.passes == true
      assert Decimal.equal?(result.final_price, Decimal.new("199.00"))
    end
  end

  # Helper functions

  defp build_request(opts \\ []) do
    %PricingRequest{
      base_price: opts[:base_price] || Decimal.new("199.00"),
      booking_date: opts[:booking_date] || ~D[2024-03-01],
      shoot_date: Keyword.get(opts, :shoot_date, ~D[2024-03-15]),
      booking_mode: opts[:booking_mode] || :specific_time,
      territory_type: opts[:territory_type] || :standard,
      products: opts[:products] || [],
      add_ons: opts[:add_ons] || [],
      travel_time_minutes: opts[:travel_time_minutes],
      has_adjacent_shoot: opts[:has_adjacent_shoot] || false
    }
  end

  defp build_context(opts \\ []) do
    %PricingContext{
      adjustments: opts[:adjustments] || [],
      minimum_margin_percent: opts[:minimum_margin_percent] || 25,
      photographer_costs: opts[:photographer_costs] || %{
        hourly_rate: Decimal.new("25.00"),
        per_mile_rate: Decimal.new("0.58")
      }
    }
  end

  defp build_adjustment(type, conditions, opts \\ []) do
    %Adjustment{
      name: opts[:name] || "Test Adjustment",
      type: type,
      modifier_type: opts[:modifier_type] || :flat,
      modifier_value: opts[:modifier_value] || Decimal.new("-25.00"),
      conditions: conditions,
      priority: opts[:priority] || 0,
      stackable: Keyword.get(opts, :stackable, true)
    }
  end
end
