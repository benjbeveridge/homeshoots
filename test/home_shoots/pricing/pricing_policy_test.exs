defmodule HomeShoots.Pricing.PricingPolicyTest do
  use ExUnit.Case, async: true

  alias HomeShoots.Pricing.PricingPolicy

  describe "changeset/2" do
    test "validates required fields" do
      changeset = PricingPolicy.changeset(%PricingPolicy{}, %{})

      refute changeset.valid?

      errors = errors_on(changeset)
      assert "can't be blank" in errors.company_id
      assert "can't be blank" in errors.name
      assert "can't be blank" in errors.effective_from
    end

    test "accepts valid data with required fields only" do
      attrs = %{
        company_id: Ecto.UUID.generate(),
        name: "Standard Pricing",
        effective_from: Date.utc_today()
      }

      changeset = PricingPolicy.changeset(%PricingPolicy{}, attrs)

      assert changeset.valid?
    end

    test "accepts valid data with all fields" do
      attrs = %{
        company_id: Ecto.UUID.generate(),
        name: "Premium Pricing",
        base_price: Decimal.new("150.00"),
        effective_from: Date.utc_today(),
        effective_to: Date.add(Date.utc_today(), 365),
        priority: 10,
        active: true,
        product_id: Ecto.UUID.generate(),
        territory_id: Ecto.UUID.generate()
      }

      changeset = PricingPolicy.changeset(%PricingPolicy{}, attrs)

      assert changeset.valid?
    end

    test "allows nil base_price" do
      attrs = %{
        company_id: Ecto.UUID.generate(),
        name: "Policy without base price",
        effective_from: Date.utc_today(),
        base_price: nil
      }

      changeset = PricingPolicy.changeset(%PricingPolicy{}, attrs)

      assert changeset.valid?
    end

    test "allows nil effective_to for open-ended policies" do
      attrs = %{
        company_id: Ecto.UUID.generate(),
        name: "Open-ended Policy",
        effective_from: Date.utc_today(),
        effective_to: nil
      }

      changeset = PricingPolicy.changeset(%PricingPolicy{}, attrs)

      assert changeset.valid?
    end

    test "defaults priority to 0" do
      policy = %PricingPolicy{}

      assert policy.priority == 0
    end

    test "defaults active to true" do
      policy = %PricingPolicy{}

      assert policy.active == true
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
