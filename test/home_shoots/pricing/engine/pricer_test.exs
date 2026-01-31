defmodule HomeShoots.Pricing.Engine.PricerTest do
  use ExUnit.Case, async: true

  alias HomeShoots.Pricing.Engine.Pricer
  alias HomeShoots.Pricing.Engine.Types.{PricingRequest, Adjustment, PricingContext, PricingResult}

  describe "calculate_price/2" do
    test "returns a PricingResult" do
      request = build_request()
      context = build_context()

      result = Pricer.calculate_price(request, context)

      assert %PricingResult{} = result
    end

    test "applies multiple discount types" do
      request = build_request(
        base_price: Decimal.new("199.00"),
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-15],
        booking_mode: :anytime
      )

      context = build_context(
        adjustments: [
          # Early bird: -$25
          build_adjustment(:lead_time, %{"min_days" => 14},
            modifier_value: Decimal.new("-25.00"),
            name: "Early Bird"
          ),
          # Flexibility: -$25
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"},
            modifier_value: Decimal.new("-25.00"),
            name: "Anytime Discount"
          )
        ]
      )

      result = Pricer.calculate_price(request, context)

      # 199 - 25 - 25 = 149
      assert Decimal.equal?(result.final_price, Decimal.new("149.00"))
      assert length(result.applied_adjustments) == 2
    end
  end

  describe "preview_adjustments/2" do
    test "returns applicable adjustments without calculating price" do
      request = build_request(
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-20],
        booking_mode: :anytime
      )

      context = build_context(
        adjustments: [
          build_adjustment(:lead_time, %{"min_days" => 14}, name: "Early Bird"),
          build_adjustment(:lead_time, %{"min_days" => 30}, name: "Way Early"),  # Won't apply
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"}, name: "Flex")
        ]
      )

      applicable = Pricer.preview_adjustments(request, context)

      assert length(applicable) == 2
      names = Enum.map(applicable, & &1.name)
      assert "Early Bird" in names
      assert "Flex" in names
      refute "Way Early" in names
    end
  end

  describe "calculate_max_savings/2" do
    test "sums all applicable discounts" do
      request = build_request(
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-15],
        booking_mode: :anytime
      )

      context = build_context(
        adjustments: [
          build_adjustment(:lead_time, %{"min_days" => 14},
            modifier_value: Decimal.new("-25.00")
          ),
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"},
            modifier_value: Decimal.new("-35.00")
          )
        ]
      )

      savings = Pricer.calculate_max_savings(request, context)

      # 25 + 35 = 60
      assert Decimal.equal?(savings, Decimal.new("60.00"))
    end

    test "calculates percent discounts correctly" do
      request = build_request(
        base_price: Decimal.new("200.00"),
        booking_mode: :anytime
      )

      context = build_context(
        adjustments: [
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"},
            modifier_type: :percent,
            modifier_value: Decimal.new("-10")  # 10% of $200 = $20
          )
        ]
      )

      savings = Pricer.calculate_max_savings(request, context)

      assert Decimal.equal?(savings, Decimal.new("20.00"))
    end

    test "ignores fees (positive adjustments)" do
      request = build_request(territory_type: :far)

      context = build_context(
        adjustments: [
          build_adjustment(:territory_distance, %{"territory_type" => "far"},
            modifier_value: Decimal.new("50.00")  # This is a fee, not a discount
          )
        ]
      )

      savings = Pricer.calculate_max_savings(request, context)

      assert Decimal.equal?(savings, Decimal.new("0"))
    end
  end

  describe "compare_booking_modes/2" do
    test "returns prices for all booking modes" do
      request = build_request(base_price: Decimal.new("199.00"))

      context = build_context(
        adjustments: [
          build_adjustment(:flexibility, %{"booking_mode" => "anytime"},
            modifier_value: Decimal.new("-25.00")
          ),
          build_adjustment(:flexibility, %{"booking_mode" => "anytime_after_date"},
            modifier_value: Decimal.new("-35.00")
          ),
          build_adjustment(:flexibility, %{"booking_mode" => "time_of_day"},
            modifier_value: Decimal.new("-15.00")
          )
        ]
      )

      comparison = Pricer.compare_booking_modes(request, context)

      assert Map.has_key?(comparison, :specific_time)
      assert Map.has_key?(comparison, :time_of_day)
      assert Map.has_key?(comparison, :anytime)
      assert Map.has_key?(comparison, :anytime_after_date)

      assert Decimal.equal?(comparison[:specific_time], Decimal.new("199.00"))
      assert Decimal.equal?(comparison[:time_of_day], Decimal.new("184.00"))
      assert Decimal.equal?(comparison[:anytime], Decimal.new("174.00"))
      assert Decimal.equal?(comparison[:anytime_after_date], Decimal.new("164.00"))
    end
  end

  describe "compare_lead_times/3" do
    test "returns prices for different lead times" do
      request = build_request(
        base_price: Decimal.new("199.00"),
        booking_date: ~D[2024-03-01]
      )

      context = build_context(
        adjustments: [
          build_adjustment(:lead_time, %{"min_days" => 14},
            modifier_value: Decimal.new("-25.00"),
            name: "Early Bird 14+"
          ),
          build_adjustment(:lead_time, %{"min_days" => 7, "max_days" => 13},
            modifier_value: Decimal.new("-15.00"),
            name: "Advance 7-13"
          ),
          build_adjustment(:lead_time, %{"min_days" => 0, "max_days" => 1},
            modifier_value: Decimal.new("50.00"),
            name: "Rush Fee"
          )
        ]
      )

      comparison = Pricer.compare_lead_times(request, context, [0, 7, 14, 30])

      assert Decimal.equal?(comparison[0], Decimal.new("249.00"))   # Rush fee
      assert Decimal.equal?(comparison[7], Decimal.new("184.00"))   # Advance discount
      assert Decimal.equal?(comparison[14], Decimal.new("174.00"))  # Early bird
      assert Decimal.equal?(comparison[30], Decimal.new("174.00"))  # Early bird
    end
  end

  describe "build_adjustments_from_records/1" do
    test "converts database records to Adjustment structs" do
      records = [
        %{
          name: "Early Bird",
          adjustment_type: "lead_time",
          modifier_type: "flat",
          modifier_value: Decimal.new("-25.00"),
          conditions: %{"min_days" => 14},
          priority: 10,
          stackable: true
        }
      ]

      adjustments = Pricer.build_adjustments_from_records(records)

      assert length(adjustments) == 1
      adj = hd(adjustments)
      assert adj.name == "Early Bird"
      assert adj.type == :lead_time
      assert adj.modifier_type == :flat
      assert Decimal.equal?(adj.modifier_value, Decimal.new("-25.00"))
    end
  end

  describe "build_request/1" do
    test "builds a PricingRequest from params" do
      params = %{
        base_price: "199.00",
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-15],
        booking_mode: :anytime,
        territory_type: :extended
      }

      request = Pricer.build_request(params)

      assert %PricingRequest{} = request
      assert Decimal.equal?(request.base_price, Decimal.new("199.00"))
      assert request.booking_mode == :anytime
      assert request.territory_type == :extended
    end
  end

  describe "format_result/1" do
    test "formats prices as currency strings" do
      result = %PricingResult{
        base_price: Decimal.new("199.00"),
        subtotal: Decimal.new("199.00"),
        adjustments_total: Decimal.new("-25.00"),
        final_price: Decimal.new("174.00"),
        applied_adjustments: [
          %Adjustment{
            name: "Discount",
            type: :flexibility,
            modifier_type: :flat,
            modifier_value: Decimal.new("-25.00"),
            amount: Decimal.new("-25.00"),
            applied: true
          }
        ]
      }

      formatted = Pricer.format_result(result)

      assert formatted.base_price == "$199.00"
      assert formatted.final_price == "$174.00"
      assert formatted.savings == "$25.00"
      assert length(formatted.applied_adjustments) == 1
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
      add_ons: opts[:add_ons] || []
    }
  end

  defp build_context(opts \\ []) do
    %PricingContext{
      adjustments: opts[:adjustments] || [],
      minimum_margin_percent: opts[:minimum_margin_percent] || 25,
      photographer_costs: opts[:photographer_costs] || %{}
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
