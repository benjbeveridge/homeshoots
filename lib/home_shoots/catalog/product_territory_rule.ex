defmodule HomeShoots.Catalog.ProductTerritoryRule do
  @moduledoc """
  Per-territory product availability and pricing.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "product_territory_rules" do
    belongs_to :company, Company
    belongs_to :product, HomeShoots.Catalog.Product
    belongs_to :territory, HomeShoots.Scheduling.Territory
    field :available, :boolean, default: true
    field :price_modifier, :decimal, default: Decimal.new(0)
    field :price_modifier_percent, :decimal
    field :minimum_notice_hours, :integer
    field :notes, :string

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id product_id territory_id)a
  @optional_fields ~w(available price_modifier price_modifier_percent minimum_notice_hours notes)a

  @doc false
  def changeset(rule, attrs) do
    rule
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> unique_constraint([:product_id, :territory_id])
  end
end
