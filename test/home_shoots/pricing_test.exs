defmodule HomeShoots.PricingTest do
  use HomeShoots.DataCase

  alias HomeShoots.Pricing
  alias HomeShoots.Pricing.{PricingPolicy, PricingAdjustment}

    import HomeShoots.PricingFixtures

  describe "pricing policies" do
    setup do
      scope = company_scope_fixture()
      %{scope: scope}
    end

    test "list_pricing_policies/1 returns all policies for scope", %{scope: scope} do
      policy = pricing_policy_fixture(scope: scope)
      policies = Pricing.list_pricing_policies(scope)

      assert length(policies) == 1
      assert hd(policies).id == policy.id
    end

    test "list_pricing_policies/2 filters by active status", %{scope: scope} do
      _active = pricing_policy_fixture(scope: scope, active: true)
      _inactive = pricing_policy_fixture(scope: scope, active: false)

      active_policies = Pricing.list_pricing_policies(scope, active: true)

      assert length(active_policies) == 1
      assert hd(active_policies).active == true
    end

    test "list_pricing_policies/2 filters by effective date", %{scope: scope} do
      today = Date.utc_today()
      past_date = Date.add(today, -30)
      future_date = Date.add(today, 30)

      _current =
        pricing_policy_fixture(
          scope: scope,
          effective_from: past_date,
          effective_to: future_date
        )

      _expired =
        pricing_policy_fixture(
          scope: scope,
          effective_from: Date.add(past_date, -60),
          effective_to: past_date
        )

      current_policies = Pricing.list_pricing_policies(scope, effective_on: today)

      assert length(current_policies) == 1
    end

    test "get_pricing_policy!/2 returns the policy with given id", %{scope: scope} do
      policy = pricing_policy_fixture(scope: scope)

      assert Pricing.get_pricing_policy!(scope, policy.id).id == policy.id
    end

    test "get_pricing_policy!/2 raises for wrong scope", %{scope: scope} do
      policy = pricing_policy_fixture(scope: scope)
      other_scope = company_scope_fixture()

      assert_raise Ecto.NoResultsError, fn ->
        Pricing.get_pricing_policy!(other_scope, policy.id)
      end
    end

    test "get_pricing_policy/2 returns nil for wrong scope", %{scope: scope} do
      policy = pricing_policy_fixture(scope: scope)
      other_scope = company_scope_fixture()

      assert Pricing.get_pricing_policy(other_scope, policy.id) == nil
    end

    test "create_pricing_policy/2 with valid data creates a policy", %{scope: scope} do
      attrs = valid_policy_attributes(name: "New Policy")

      assert {:ok, %PricingPolicy{} = policy} = Pricing.create_pricing_policy(scope, attrs)
      assert policy.name == "New Policy"
      assert policy.active == true
    end

    test "create_pricing_policy/2 with invalid data returns error changeset", %{scope: scope} do
      assert {:error, %Ecto.Changeset{}} = Pricing.create_pricing_policy(scope, %{})
    end

    test "update_pricing_policy/2 with valid data updates the policy", %{scope: scope} do
      policy = pricing_policy_fixture(scope: scope)

      assert {:ok, %PricingPolicy{} = updated} =
               Pricing.update_pricing_policy(policy, %{name: "Updated Name"})

      assert updated.name == "Updated Name"
    end

    test "update_pricing_policy/2 with invalid data returns error changeset", %{scope: scope} do
      policy = pricing_policy_fixture(scope: scope)

      assert {:error, %Ecto.Changeset{}} = Pricing.update_pricing_policy(policy, %{name: nil})
    end

    test "delete_pricing_policy/1 deletes the policy", %{scope: scope} do
      policy = pricing_policy_fixture(scope: scope)

      assert {:ok, %PricingPolicy{}} = Pricing.delete_pricing_policy(policy)
      assert Pricing.get_pricing_policy(scope, policy.id) == nil
    end

    test "change_pricing_policy/1 returns a changeset", %{scope: scope} do
      policy = pricing_policy_fixture(scope: scope)

      assert %Ecto.Changeset{} = Pricing.change_pricing_policy(policy)
    end
  end

  describe "pricing adjustments" do
    setup do
      scope = company_scope_fixture()
      %{scope: scope}
    end

    test "list_pricing_adjustments/1 returns all adjustments for scope", %{scope: scope} do
      adjustment = pricing_adjustment_fixture(scope: scope)
      adjustments = Pricing.list_pricing_adjustments(scope)

      assert length(adjustments) == 1
      assert hd(adjustments).id == adjustment.id
    end

    test "list_pricing_adjustments/2 filters by active status", %{scope: scope} do
      _active = pricing_adjustment_fixture(scope: scope, active: true)
      _inactive = pricing_adjustment_fixture(scope: scope, active: false)

      active_adjustments = Pricing.list_pricing_adjustments(scope, active: true)

      assert length(active_adjustments) == 1
      assert hd(active_adjustments).active == true
    end

    test "list_pricing_adjustments/2 filters by adjustment_type", %{scope: scope} do
      _lead_time = pricing_adjustment_fixture(scope: scope, adjustment_type: "lead_time")
      _demand = pricing_adjustment_fixture(scope: scope, adjustment_type: "demand")

      lead_time_adjustments = Pricing.list_pricing_adjustments(scope, adjustment_type: "lead_time")

      assert length(lead_time_adjustments) == 1
      assert hd(lead_time_adjustments).adjustment_type == "lead_time"
    end

    test "get_pricing_adjustment!/2 returns the adjustment with given id", %{scope: scope} do
      adjustment = pricing_adjustment_fixture(scope: scope)

      assert Pricing.get_pricing_adjustment!(scope, adjustment.id).id == adjustment.id
    end

    test "get_pricing_adjustment!/2 raises for wrong scope", %{scope: scope} do
      adjustment = pricing_adjustment_fixture(scope: scope)
      other_scope = company_scope_fixture()

      assert_raise Ecto.NoResultsError, fn ->
        Pricing.get_pricing_adjustment!(other_scope, adjustment.id)
      end
    end

    test "create_pricing_adjustment/2 with valid data creates an adjustment", %{scope: scope} do
      attrs = valid_adjustment_attributes(name: "New Adjustment")

      assert {:ok, %PricingAdjustment{} = adjustment} =
               Pricing.create_pricing_adjustment(scope, attrs)

      assert adjustment.name == "New Adjustment"
      assert adjustment.adjustment_type == "lead_time"
      assert adjustment.modifier_type == "flat"
    end

    test "create_pricing_adjustment/2 with invalid adjustment_type returns error", %{scope: scope} do
      attrs = valid_adjustment_attributes(adjustment_type: "invalid_type")

      assert {:error, changeset} = Pricing.create_pricing_adjustment(scope, attrs)
      assert "is invalid" in errors_on(changeset).adjustment_type
    end

    test "create_pricing_adjustment/2 with invalid modifier_type returns error", %{scope: scope} do
      attrs = valid_adjustment_attributes(modifier_type: "invalid_type")

      assert {:error, changeset} = Pricing.create_pricing_adjustment(scope, attrs)
      assert "is invalid" in errors_on(changeset).modifier_type
    end

    test "update_pricing_adjustment/2 with valid data updates the adjustment", %{scope: scope} do
      adjustment = pricing_adjustment_fixture(scope: scope)

      assert {:ok, %PricingAdjustment{} = updated} =
               Pricing.update_pricing_adjustment(adjustment, %{name: "Updated Name"})

      assert updated.name == "Updated Name"
    end

    test "delete_pricing_adjustment/1 deletes the adjustment", %{scope: scope} do
      adjustment = pricing_adjustment_fixture(scope: scope)

      assert {:ok, %PricingAdjustment{}} = Pricing.delete_pricing_adjustment(adjustment)
      assert Pricing.get_pricing_adjustment(scope, adjustment.id) == nil
    end

    test "change_pricing_adjustment/1 returns a changeset", %{scope: scope} do
      adjustment = pricing_adjustment_fixture(scope: scope)

      assert %Ecto.Changeset{} = Pricing.change_pricing_adjustment(adjustment)
    end
  end
end
