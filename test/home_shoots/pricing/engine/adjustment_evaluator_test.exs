defmodule HomeShoots.Pricing.Engine.AdjustmentEvaluatorTest do
  use ExUnit.Case, async: true

  alias HomeShoots.Pricing.Engine.AdjustmentEvaluator
  alias HomeShoots.Pricing.Engine.Types.{PricingRequest, Adjustment}

  describe "evaluate_adjustments/2" do
    test "returns only adjustments that apply" do
      request = build_request(
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-15],
        booking_mode: :anytime
      )

      adjustments = [
        build_adjustment(:lead_time, %{"min_days" => 14}),  # Applies (14 days)
        build_adjustment(:lead_time, %{"min_days" => 21}),  # Doesn't apply (only 14 days)
        build_adjustment(:flexibility, %{"booking_mode" => "anytime"}),  # Applies
        build_adjustment(:flexibility, %{"booking_mode" => "specific_time"})  # Doesn't apply
      ]

      applicable = AdjustmentEvaluator.evaluate_adjustments(adjustments, request)

      assert length(applicable) == 2
      assert Enum.any?(applicable, &(&1.type == :lead_time))
      assert Enum.any?(applicable, &(&1.type == :flexibility))
    end

    test "returns adjustments sorted by priority" do
      request = build_request(booking_mode: :anytime)

      adjustments = [
        build_adjustment(:flexibility, %{"booking_mode" => "anytime"}, priority: 30),
        build_adjustment(:flexibility, %{"booking_mode" => "anytime"}, priority: 10),
        build_adjustment(:flexibility, %{"booking_mode" => "anytime"}, priority: 20)
      ]

      applicable = AdjustmentEvaluator.evaluate_adjustments(adjustments, request)

      priorities = Enum.map(applicable, & &1.priority)
      assert priorities == [10, 20, 30]
    end
  end

  describe "evaluate_lead_time/2" do
    test "applies when days ahead is within range" do
      request = build_request(
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-15]  # 14 days ahead
      )

      # Min 7 days, max 21 days - 14 days should match
      adj = build_adjustment(:lead_time, %{"min_days" => 7, "max_days" => 21})
      assert AdjustmentEvaluator.evaluate_lead_time(adj, request)
    end

    test "does not apply when below min_days" do
      request = build_request(
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-03]  # 2 days ahead
      )

      adj = build_adjustment(:lead_time, %{"min_days" => 7})
      refute AdjustmentEvaluator.evaluate_lead_time(adj, request)
    end

    test "does not apply when above max_days" do
      request = build_request(
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-04-01]  # 31 days ahead
      )

      adj = build_adjustment(:lead_time, %{"min_days" => 7, "max_days" => 21})
      refute AdjustmentEvaluator.evaluate_lead_time(adj, request)
    end

    test "applies when no max_days specified" do
      request = build_request(
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-06-01]  # 92 days ahead
      )

      adj = build_adjustment(:lead_time, %{"min_days" => 14})
      assert AdjustmentEvaluator.evaluate_lead_time(adj, request)
    end

    test "does not apply when shoot_date is nil" do
      request = build_request(booking_date: ~D[2024-03-01], shoot_date: nil)

      adj = build_adjustment(:lead_time, %{"min_days" => 0})
      refute AdjustmentEvaluator.evaluate_lead_time(adj, request)
    end
  end

  describe "days_until_shoot/1" do
    test "calculates correct number of days" do
      request = build_request(
        booking_date: ~D[2024-03-01],
        shoot_date: ~D[2024-03-15]
      )

      assert AdjustmentEvaluator.days_until_shoot(request) == 14
    end

    test "returns nil when dates are missing" do
      assert AdjustmentEvaluator.days_until_shoot(build_request(shoot_date: nil)) == nil
    end
  end

  describe "evaluate_flexibility/2" do
    test "applies when booking mode matches" do
      request = build_request(booking_mode: :anytime)
      adj = build_adjustment(:flexibility, %{"booking_mode" => "anytime"})

      assert AdjustmentEvaluator.evaluate_flexibility(adj, request)
    end

    test "does not apply when booking mode differs" do
      request = build_request(booking_mode: :specific_time)
      adj = build_adjustment(:flexibility, %{"booking_mode" => "anytime"})

      refute AdjustmentEvaluator.evaluate_flexibility(adj, request)
    end

    test "handles atom booking modes in conditions" do
      request = build_request(booking_mode: :time_of_day)
      adj = build_adjustment(:flexibility, %{"booking_mode" => :time_of_day})

      assert AdjustmentEvaluator.evaluate_flexibility(adj, request)
    end
  end

  describe "evaluate_territory_distance/2" do
    test "applies for extended territory" do
      request = build_request(territory_type: :extended)
      adj = build_adjustment(:territory_distance, %{"territory_type" => "extended"})

      assert AdjustmentEvaluator.evaluate_territory_distance(adj, request)
    end

    test "applies for far territory" do
      request = build_request(territory_type: :far)
      adj = build_adjustment(:territory_distance, %{"territory_type" => "far"})

      assert AdjustmentEvaluator.evaluate_territory_distance(adj, request)
    end

    test "applies for remote territory" do
      request = build_request(territory_type: :remote)
      adj = build_adjustment(:territory_distance, %{"territory_type" => "remote"})

      assert AdjustmentEvaluator.evaluate_territory_distance(adj, request)
    end

    test "does not apply when territory type doesn't match" do
      request = build_request(territory_type: :standard)
      adj = build_adjustment(:territory_distance, %{"territory_type" => "far"})

      refute AdjustmentEvaluator.evaluate_territory_distance(adj, request)
    end
  end

  describe "evaluate_routing_efficiency/2" do
    test "applies when has adjacent shoot and low travel time" do
      request = build_request(
        has_adjacent_shoot: true,
        travel_time_minutes: 10
      )

      adj = build_adjustment(:routing_efficiency, %{
        "has_adjacent_shoot" => true,
        "travel_time_minutes" => %{"max" => 15}
      })

      assert AdjustmentEvaluator.evaluate_routing_efficiency(adj, request)
    end

    test "does not apply when no adjacent shoot" do
      request = build_request(
        has_adjacent_shoot: false,
        travel_time_minutes: 10
      )

      adj = build_adjustment(:routing_efficiency, %{
        "has_adjacent_shoot" => true,
        "travel_time_minutes" => %{"max" => 15}
      })

      refute AdjustmentEvaluator.evaluate_routing_efficiency(adj, request)
    end

    test "does not apply when travel time exceeds max" do
      request = build_request(
        has_adjacent_shoot: true,
        travel_time_minutes: 30
      )

      adj = build_adjustment(:routing_efficiency, %{
        "has_adjacent_shoot" => true,
        "travel_time_minutes" => %{"max" => 15}
      })

      refute AdjustmentEvaluator.evaluate_routing_efficiency(adj, request)
    end
  end

  # Helper functions

  defp build_request(opts \\ []) do
    %PricingRequest{
      base_price: opts[:base_price] || Decimal.new("199.00"),
      booking_date: opts[:booking_date] || ~D[2024-03-01],
      shoot_date: Keyword.get(opts, :shoot_date, ~D[2024-03-15]),
      territory_id: opts[:territory_id],
      booking_mode: opts[:booking_mode] || :specific_time,
      territory_type: opts[:territory_type] || :standard,
      travel_time_minutes: opts[:travel_time_minutes],
      has_adjacent_shoot: opts[:has_adjacent_shoot] || false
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
