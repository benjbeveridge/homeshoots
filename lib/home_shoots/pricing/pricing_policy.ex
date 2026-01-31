defmodule HomeShoots.Pricing.PricingPolicy do
  @moduledoc """
  Base pricing rules by product and optionally territory.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "pricing_policies" do
    belongs_to :company, Company
    belongs_to :product, HomeShoots.Catalog.Product
    belongs_to :territory, HomeShoots.Scheduling.Territory
    field :name, :string
    field :base_price, :decimal
    field :effective_from, :date
    field :effective_to, :date
    field :priority, :integer, default: 0
    field :active, :boolean, default: true

    has_many :pricing_adjustments, HomeShoots.Pricing.PricingAdjustment, foreign_key: :policy_id

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id name effective_from)a
  @optional_fields ~w(product_id territory_id base_price effective_to priority active)a

  @doc false
  def changeset(policy, attrs) do
    policy
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
  end
end
