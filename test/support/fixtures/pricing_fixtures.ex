defmodule HomeShoots.PricingFixtures do
  @moduledoc """
  Test helpers for creating pricing entities.
  """

  alias HomeShoots.Pricing
  alias HomeShoots.Accounts
  alias HomeShoots.Accounts.Scope

  def valid_policy_attributes(attrs \\ %{}) do
    attrs = to_map(attrs)

    Map.merge(
      %{
        name: "Test Policy #{System.unique_integer([:positive])}",
        base_price: Decimal.new("100.00"),
        effective_from: Date.utc_today(),
        priority: 0,
        active: true
      },
      attrs
    )
  end

  def valid_adjustment_attributes(attrs \\ %{}) do
    attrs = to_map(attrs)

    Map.merge(
      %{
        name: "Test Adjustment #{System.unique_integer([:positive])}",
        adjustment_type: "lead_time",
        modifier_type: "flat",
        modifier_value: Decimal.new("-10.00"),
        conditions: %{},
        priority: 0,
        stackable: true,
        active: true
      },
      attrs
    )
  end

  @doc """
  Creates a company and returns a scope for it.
  """
  def company_scope_fixture(attrs \\ %{}) do
    attrs = to_map(attrs)
    unique_id = System.unique_integer([:positive])

    company_attrs =
      Map.merge(
        %{
          name: "Test Company #{unique_id}",
          slug: "test-company-#{unique_id}"
        },
        attrs
      )

    {:ok, company} = Accounts.create_company(company_attrs)
    Scope.for_company(company)
  end

  def pricing_policy_fixture(attrs \\ %{}) do
    attrs = to_map(attrs)
    scope = Map.get(attrs, :scope) || company_scope_fixture()
    attrs = Map.delete(attrs, :scope)

    {:ok, policy} =
      attrs
      |> valid_policy_attributes()
      |> then(&Pricing.create_pricing_policy(scope, &1))

    policy
  end

  def pricing_adjustment_fixture(attrs \\ %{}) do
    attrs = to_map(attrs)
    scope = Map.get(attrs, :scope) || company_scope_fixture()
    attrs = Map.delete(attrs, :scope)

    {:ok, adjustment} =
      attrs
      |> valid_adjustment_attributes()
      |> then(&Pricing.create_pricing_adjustment(scope, &1))

    adjustment
  end

  defp to_map(attrs) when is_list(attrs), do: Map.new(attrs)
  defp to_map(attrs) when is_map(attrs), do: attrs
end
