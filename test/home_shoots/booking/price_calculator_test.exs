defmodule HomeShoots.Booking.PriceCalculatorTest do
  use HomeShoots.DataCase, async: false

  alias HomeShoots.Booking.PriceCalculator
  alias HomeShoots.Catalog
  alias HomeShoots.Scheduling
  alias HomeShoots.Pricing
  alias HomeShoots.Accounts
  alias HomeShoots.Accounts.Scope

  import HomeShoots.AccountsFixtures, only: [company_fixture: 0]

  describe "calculate/1" do
    setup do
      suffix = System.unique_integer([:positive])
      company = company_fixture()
      scope = Scope.for_company(company)

      # Create products
      {:ok, product1} =
        Catalog.create_product(scope, %{
          name: "Standard Photography",
          slug: "standard-photography-#{suffix}",
          category: "photography",
          base_price: Decimal.new("199.00"),
          duration_minutes: 60,
          active: true
        })

      {:ok, product2} =
        Catalog.create_product(scope, %{
          name: "Premium Photography",
          slug: "premium-photography-#{suffix}",
          category: "photography",
          base_price: Decimal.new("299.00"),
          duration_minutes: 90,
          active: true
        })

      # Create add-on
      {:ok, add_on} =
        Catalog.create_add_on(scope, %{
          name: "Drone Footage",
          slug: "drone-footage-#{suffix}",
          price: Decimal.new("75.00"),
          additional_duration: 30,
          active: true
        })

      # Create territory
      {:ok, territory} =
        Scheduling.create_territory(scope, %{
          name: "Price Test Territory",
          slug: "price-test-territory-#{suffix}",
          center_lat: Decimal.new("37.7749"),
          center_lng: Decimal.new("-122.4194"),
          radius_miles: Decimal.new("10"),
          active: true
        })

      %{
        scope: scope,
        product1: product1,
        product2: product2,
        add_on: add_on,
        territory: territory
      }
    end

    test "calculates price for single product", %{product1: product1} do
      params = %{
        product_ids: [product1.id],
        booking_mode: :specific_time,
        shoot_date: Date.add(Date.utc_today(), 7)
      }

      assert {:ok, result} = PriceCalculator.calculate(params)
      assert Decimal.equal?(result.base_price, Decimal.new("199.00"))
      assert Decimal.equal?(result.final_price, Decimal.new("199.00"))
    end

    test "calculates price for multiple products", %{product1: product1, product2: product2} do
      params = %{
        product_ids: [product1.id, product2.id],
        booking_mode: :specific_time,
        shoot_date: Date.add(Date.utc_today(), 7)
      }

      assert {:ok, result} = PriceCalculator.calculate(params)
      # 199 + 299 = 498
      assert Decimal.equal?(result.base_price, Decimal.new("498.00"))
    end

    test "calculates price with add-ons", %{product1: product1, add_on: add_on} do
      params = %{
        product_ids: [product1.id],
        add_on_ids: [add_on.id],
        booking_mode: :specific_time,
        shoot_date: Date.add(Date.utc_today(), 7)
      }

      assert {:ok, result} = PriceCalculator.calculate(params)
      assert Decimal.equal?(result.base_price, Decimal.new("199.00"))
      # Add-ons are added to the final price
    end

    test "returns error for invalid product" do
      params = %{
        product_ids: [Ecto.UUID.generate()],
        booking_mode: :specific_time,
        shoot_date: Date.add(Date.utc_today(), 7)
      }

      assert {:error, :invalid_product} = PriceCalculator.calculate(params)
    end

    test "returns error for invalid add-on", %{product1: product1} do
      params = %{
        product_ids: [product1.id],
        add_on_ids: [Ecto.UUID.generate()],
        booking_mode: :specific_time,
        shoot_date: Date.add(Date.utc_today(), 7)
      }

      assert {:error, :invalid_add_on} = PriceCalculator.calculate(params)
    end

    test "calculates price with territory", %{product1: product1, territory: territory} do
      params = %{
        product_ids: [product1.id],
        territory_id: territory.id,
        booking_mode: :specific_time,
        shoot_date: Date.add(Date.utc_today(), 7)
      }

      assert {:ok, result} = PriceCalculator.calculate(params)
      assert Decimal.equal?(result.base_price, Decimal.new("199.00"))
    end

    test "handles empty product list" do
      params = %{
        product_ids: [],
        booking_mode: :specific_time,
        shoot_date: Date.add(Date.utc_today(), 7)
      }

      assert {:ok, result} = PriceCalculator.calculate(params)
      assert Decimal.equal?(result.base_price, Decimal.new("0"))
    end
  end

  describe "calculate/1 with pricing adjustments" do
    setup do
      suffix = System.unique_integer([:positive])
      company = company_fixture()
      scope = Scope.for_company(company)

      {:ok, product} =
        Catalog.create_product(scope, %{
          name: "Test Product",
          slug: "test-product-adj-#{suffix}",
          category: "photography",
          base_price: Decimal.new("200.00"),
          duration_minutes: 60,
          active: true
        })

      # Create a pricing policy
      {:ok, policy} =
        Pricing.create_pricing_policy(scope, %{
          name: "Test Policy #{suffix}",
          description: "A test pricing policy",
          active: true,
          effective_from: Date.add(Date.utc_today(), -30)
        })

      # Create early bird adjustment
      {:ok, _adjustment} =
        Pricing.create_pricing_adjustment(scope, %{
          policy_id: policy.id,
          name: "Early Bird Discount",
          adjustment_type: "lead_time",
          modifier_type: "flat",
          modifier_value: Decimal.new("-25.00"),
          conditions: %{"min_days" => 14},
          priority: 10,
          stackable: true,
          active: true
        })

      # Create flexibility adjustment
      {:ok, _adjustment2} =
        Pricing.create_pricing_adjustment(scope, %{
          policy_id: policy.id,
          name: "Anytime Discount",
          adjustment_type: "flexibility",
          modifier_type: "flat",
          modifier_value: Decimal.new("-30.00"),
          conditions: %{"booking_mode" => "anytime"},
          priority: 20,
          stackable: true,
          active: true
        })

      %{scope: scope, product: product, policy: policy}
    end

    test "applies early bird discount", %{product: product} do
      params = %{
        product_ids: [product.id],
        booking_mode: :specific_time,
        booking_date: Date.utc_today(),
        shoot_date: Date.add(Date.utc_today(), 21)  # 21 days out
      }

      assert {:ok, result} = PriceCalculator.calculate(params)
      # Should get early bird discount: 200 - 25 = 175
      assert Decimal.equal?(result.final_price, Decimal.new("175.00"))
      assert Enum.any?(result.applied_adjustments, &(&1.name == "Early Bird Discount"))
    end

    test "applies flexibility discount", %{product: product} do
      params = %{
        product_ids: [product.id],
        booking_mode: :anytime,
        booking_date: Date.utc_today(),
        shoot_date: Date.add(Date.utc_today(), 3)  # 3 days out
      }

      assert {:ok, result} = PriceCalculator.calculate(params)
      # Should get flexibility discount: 200 - 30 = 170
      assert Decimal.equal?(result.final_price, Decimal.new("170.00"))
      assert Enum.any?(result.applied_adjustments, &(&1.name == "Anytime Discount"))
    end

    test "stacks multiple discounts", %{product: product} do
      params = %{
        product_ids: [product.id],
        booking_mode: :anytime,
        booking_date: Date.utc_today(),
        shoot_date: Date.add(Date.utc_today(), 21)  # 21 days out + anytime
      }

      assert {:ok, result} = PriceCalculator.calculate(params)
      # Should get both: 200 - 25 - 30 = 145
      assert Decimal.equal?(result.final_price, Decimal.new("145.00"))
      assert length(result.applied_adjustments) == 2
    end
  end

  describe "compare_booking_modes/1" do
    setup do
      suffix = System.unique_integer([:positive])
      company = company_fixture()
      scope = Scope.for_company(company)

      {:ok, product} =
        Catalog.create_product(scope, %{
          name: "Compare Product",
          slug: "compare-product-#{suffix}",
          category: "photography",
          base_price: Decimal.new("199.00"),
          duration_minutes: 60,
          active: true
        })

      {:ok, policy} =
        Pricing.create_pricing_policy(scope, %{
          name: "Compare Policy #{suffix}",
          active: true,
          effective_from: Date.add(Date.utc_today(), -30)
        })

      {:ok, _} =
        Pricing.create_pricing_adjustment(scope, %{
          policy_id: policy.id,
          name: "Time of Day Discount",
          adjustment_type: "flexibility",
          modifier_type: "flat",
          modifier_value: Decimal.new("-15.00"),
          conditions: %{"booking_mode" => "time_of_day"},
          priority: 10,
          stackable: true,
          active: true
        })

      {:ok, _} =
        Pricing.create_pricing_adjustment(scope, %{
          policy_id: policy.id,
          name: "Anytime Discount",
          adjustment_type: "flexibility",
          modifier_type: "flat",
          modifier_value: Decimal.new("-25.00"),
          conditions: %{"booking_mode" => "anytime"},
          priority: 20,
          stackable: true,
          active: true
        })

      %{scope: scope, product: product}
    end

    test "returns prices for all booking modes", %{product: product} do
      params = %{
        product_ids: [product.id],
        shoot_date: Date.add(Date.utc_today(), 7)
      }

      assert {:ok, comparison} = PriceCalculator.compare_booking_modes(params)
      assert Map.has_key?(comparison, :specific_time)
      assert Map.has_key?(comparison, :time_of_day)
      assert Map.has_key?(comparison, :anytime)
      assert Map.has_key?(comparison, :anytime_after_date)
    end
  end

  describe "get_max_savings/1" do
    setup do
      suffix = System.unique_integer([:positive])
      company = company_fixture()
      scope = Scope.for_company(company)

      {:ok, product} =
        Catalog.create_product(scope, %{
          name: "Savings Product",
          slug: "savings-product-#{suffix}",
          category: "photography",
          base_price: Decimal.new("200.00"),
          duration_minutes: 60,
          active: true
        })

      {:ok, policy} =
        Pricing.create_pricing_policy(scope, %{
          name: "Savings Policy #{suffix}",
          active: true,
          effective_from: Date.add(Date.utc_today(), -30)
        })

      {:ok, _} =
        Pricing.create_pricing_adjustment(scope, %{
          policy_id: policy.id,
          name: "Max Discount",
          adjustment_type: "flexibility",
          modifier_type: "flat",
          modifier_value: Decimal.new("-50.00"),
          conditions: %{"booking_mode" => "anytime_after_date"},
          priority: 10,
          stackable: true,
          active: true
        })

      %{scope: scope, product: product}
    end

    test "returns maximum potential savings", %{product: product} do
      params = %{
        product_ids: [product.id],
        shoot_date: Date.add(Date.utc_today(), 7)
      }

      assert {:ok, savings} = PriceCalculator.get_max_savings(params)
      assert Decimal.compare(savings, Decimal.new("0")) == :gt
    end
  end

  describe "calculate_for_slot/2" do
    setup do
      suffix = System.unique_integer([:positive])
      company = company_fixture()
      scope = Scope.for_company(company)

      {:ok, product} =
        Catalog.create_product(scope, %{
          name: "Slot Product",
          slug: "slot-product-#{suffix}",
          category: "photography",
          base_price: Decimal.new("199.00"),
          duration_minutes: 60,
          active: true
        })

      {:ok, user} =
        Accounts.register_user(%{
          email: "slot-photographer#{suffix}@example.com",
          first_name: "Slot",
          last_name: "Photographer",
          company_id: company.id
        })

      {:ok, photographer} =
        Accounts.create_photographer(scope, user, %{
          hourly_rate: Decimal.new("40.00"),
          per_mile_rate: Decimal.new("0.50")
        })

      %{scope: scope, product: product, photographer: photographer}
    end

    test "calculates price for a specific slot", %{product: product, photographer: photographer} do
      booking_params = %{
        product_ids: [product.id],
        booking_mode: :specific_time
      }

      slot = %{
        photographer_id: photographer.id,
        date: Date.add(Date.utc_today(), 7),
        start_time: ~T[10:00:00],
        ranking_factors: %{
          travel_efficiency: 0.8,
          gap_utilization: 0.5
        }
      }

      assert {:ok, result} = PriceCalculator.calculate_for_slot(booking_params, slot)
      assert Decimal.equal?(result.base_price, Decimal.new("199.00"))
    end
  end
end
