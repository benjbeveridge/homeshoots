defmodule HomeShoots.Pricing.PricingAdjustment do
  @moduledoc """
  Dynamic pricing modifiers.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "pricing_adjustments" do
    belongs_to :company, Company
    belongs_to :policy, HomeShoots.Pricing.PricingPolicy
    field :name, :string
    field :adjustment_type, :string
    field :conditions, :map
    field :modifier_type, :string
    field :modifier_value, :decimal
    field :min_amount, :decimal
    field :max_amount, :decimal
    field :priority, :integer, default: 0
    field :stackable, :boolean, default: true
    field :description, :string
    field :internal_notes, :string
    field :active, :boolean, default: true

    timestamps(type: :utc_datetime)
  end

  @adjustment_types ~w(lead_time routing_efficiency flexibility territory_distance profitability twilight demand manual_waiver)
  @modifier_types ~w(flat percentage)

  @adjustment_type_config %{
    "lead_time" => %{label: "Lead Time", icon: "hero-clock", color: "primary", order: 1},
    "flexibility" => %{label: "Flexibility", icon: "hero-arrows-right-left", color: "secondary", order: 2},
    "territory_distance" => %{label: "Territory Distance", icon: "hero-map-pin", color: "accent", order: 3},
    "routing_efficiency" => %{label: "Routing Efficiency", icon: "hero-map", color: "info", order: 4},
    "profitability" => %{label: "Profitability", icon: "hero-chart-bar", color: "success", order: 5},
    "twilight" => %{label: "Twilight", icon: "hero-moon", color: "warning", order: 6},
    "demand" => %{label: "Demand", icon: "hero-fire", color: "error", order: 7},
    "manual_waiver" => %{label: "Manual Waivers", icon: "hero-receipt-percent", color: "warning", order: 8}
  }

  def adjustment_types, do: @adjustment_types
  def modifier_types, do: @modifier_types
  def adjustment_type_config, do: @adjustment_type_config

  @doc """
  Returns adjustment types as options for select fields.
  """
  def adjustment_type_options do
    Enum.map(@adjustment_type_config, fn {key, config} -> {config.label, key} end)
    |> Enum.sort_by(fn {_label, key} -> @adjustment_type_config[key].order end)
  end

  @doc """
  Returns modifier types as options for select fields.
  """
  def modifier_type_options do
    [{"Flat Amount ($)", "flat"}, {"Percentage (%)", "percentage"}]
  end

  @doc """
  Gets the display config for an adjustment type.
  """
  def get_type_config(type) do
    Map.get(@adjustment_type_config, type, %{label: type, icon: "hero-adjustments-horizontal", color: "neutral", order: 99})
  end

  @required_fields ~w(company_id name adjustment_type conditions modifier_type modifier_value)a
  @optional_fields ~w(policy_id min_amount max_amount priority stackable description internal_notes active)a

  @doc false
  def changeset(adjustment, attrs) do
    adjustment
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:adjustment_type, @adjustment_types)
    |> validate_inclusion(:modifier_type, @modifier_types)
  end
end
