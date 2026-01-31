defmodule HomeShoots.Pricing.PricingAdjustmentTest do
  use ExUnit.Case, async: true

  alias HomeShoots.Pricing.PricingAdjustment

  describe "adjustment_types/0" do
    test "returns all valid adjustment types" do
      types = PricingAdjustment.adjustment_types()

      assert is_list(types)
      assert "lead_time" in types
      assert "flexibility" in types
      assert "territory_distance" in types
      assert "routing_efficiency" in types
      assert "profitability" in types
      assert "twilight" in types
      assert "demand" in types
      assert "manual_waiver" in types
    end
  end

  describe "modifier_types/0" do
    test "returns flat and percentage" do
      types = PricingAdjustment.modifier_types()

      assert types == ~w(flat percentage)
    end
  end

  describe "adjustment_type_options/0" do
    test "returns options sorted by order" do
      options = PricingAdjustment.adjustment_type_options()

      assert is_list(options)
      assert length(options) == 8

      # Check first and last are in correct order
      {first_label, first_key} = hd(options)
      {last_label, last_key} = List.last(options)

      assert first_label == "Lead Time"
      assert first_key == "lead_time"
      assert last_label == "Manual Waivers"
      assert last_key == "manual_waiver"
    end

    test "returns tuples of {label, key}" do
      options = PricingAdjustment.adjustment_type_options()

      for {label, key} <- options do
        assert is_binary(label)
        assert is_binary(key)
        assert key in PricingAdjustment.adjustment_types()
      end
    end
  end

  describe "modifier_type_options/0" do
    test "returns options for select fields" do
      options = PricingAdjustment.modifier_type_options()

      assert options == [
               {"Flat Amount ($)", "flat"},
               {"Percentage (%)", "percentage"}
             ]
    end
  end

  describe "get_type_config/1" do
    test "returns config for known adjustment type" do
      config = PricingAdjustment.get_type_config("lead_time")

      assert config.label == "Lead Time"
      assert config.icon == "hero-clock"
      assert config.color == "primary"
      assert config.order == 1
    end

    test "returns default config for unknown type" do
      config = PricingAdjustment.get_type_config("unknown_type")

      assert config.label == "unknown_type"
      assert config.icon == "hero-adjustments-horizontal"
      assert config.color == "neutral"
      assert config.order == 99
    end

    test "returns correct config for all known types" do
      types = PricingAdjustment.adjustment_types()

      for type <- types do
        config = PricingAdjustment.get_type_config(type)

        assert is_binary(config.label)
        assert is_binary(config.icon)
        assert is_binary(config.color)
        assert is_integer(config.order)
        assert config.order >= 1 and config.order <= 8
      end
    end
  end

  describe "changeset/2" do
    test "validates required fields" do
      changeset = PricingAdjustment.changeset(%PricingAdjustment{}, %{})

      refute changeset.valid?

      errors = errors_on(changeset)
      assert "can't be blank" in errors.company_id
      assert "can't be blank" in errors.name
      assert "can't be blank" in errors.adjustment_type
      assert "can't be blank" in errors.conditions
      assert "can't be blank" in errors.modifier_type
      assert "can't be blank" in errors.modifier_value
    end

    test "validates adjustment_type inclusion" do
      attrs = %{
        company_id: Ecto.UUID.generate(),
        name: "Test",
        adjustment_type: "invalid",
        conditions: %{},
        modifier_type: "flat",
        modifier_value: Decimal.new("10.00")
      }

      changeset = PricingAdjustment.changeset(%PricingAdjustment{}, attrs)

      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).adjustment_type
    end

    test "validates modifier_type inclusion" do
      attrs = %{
        company_id: Ecto.UUID.generate(),
        name: "Test",
        adjustment_type: "lead_time",
        conditions: %{},
        modifier_type: "invalid",
        modifier_value: Decimal.new("10.00")
      }

      changeset = PricingAdjustment.changeset(%PricingAdjustment{}, attrs)

      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).modifier_type
    end

    test "accepts valid data" do
      attrs = %{
        company_id: Ecto.UUID.generate(),
        name: "Same Day Fee",
        adjustment_type: "lead_time",
        conditions: %{"min_days" => 0, "max_days" => 1},
        modifier_type: "flat",
        modifier_value: Decimal.new("25.00"),
        description: "Fee for same-day bookings",
        stackable: true,
        active: true
      }

      changeset = PricingAdjustment.changeset(%PricingAdjustment{}, attrs)

      assert changeset.valid?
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
