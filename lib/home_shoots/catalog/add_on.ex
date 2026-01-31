defmodule HomeShoots.Catalog.AddOn do
  @moduledoc """
  Optional additions to products (twilight upgrade, drone, 3D tour, etc).
  Can also be used for upsells.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "add_ons" do
    belongs_to :company, Company
    belongs_to :product, HomeShoots.Catalog.Product
    field :name, :string
    field :slug, :string
    field :description, :string
    field :price, :decimal
    field :additional_duration, :integer, default: 0
    field :is_upsell, :boolean, default: false
    field :upsell_conditions, :map
    field :requires_products, {:array, :binary_id}
    field :incompatible_with, {:array, :binary_id}
    field :sort_order, :integer, default: 0
    field :active, :boolean, default: true

    has_many :conditional_questions, HomeShoots.Catalog.ConditionalQuestion
    has_many :order_items, HomeShoots.Commerce.OrderItem

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id name slug price)a
  @optional_fields ~w(product_id description additional_duration is_upsell upsell_conditions
                      requires_products incompatible_with sort_order active)a

  @doc false
  def changeset(add_on, attrs) do
    add_on
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:price, greater_than_or_equal_to: 0)
    |> validate_number(:additional_duration, greater_than_or_equal_to: 0)
    |> unique_constraint([:company_id, :slug])
    |> generate_slug()
  end

  defp generate_slug(changeset) do
    # Only generate slug if not already provided
    case {get_change(changeset, :slug), get_change(changeset, :name)} do
      {nil, nil} -> changeset
      {nil, name} ->
        slug = name |> String.downcase() |> String.replace(~r/[^a-z0-9]+/, "-") |> String.trim("-")
        put_change(changeset, :slug, slug)
      {_slug, _name} -> changeset  # slug already provided, don't override
    end
  end

  @doc """
  Checks if this is a twilight add-on.
  """
  def twilight?(%__MODULE__{slug: slug}) do
    String.contains?(slug, "twilight")
  end
end
