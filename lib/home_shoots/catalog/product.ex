defmodule HomeShoots.Catalog.Product do
  @moduledoc """
  Service offerings (photo packages, video, staging, etc).
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "products" do
    belongs_to :company, Company
    field :name, :string
    field :slug, :string
    field :description, :string
    field :category, :string
    field :base_price, :decimal
    field :duration_minutes, :integer
    field :deliverable_count, :integer
    field :turnaround_hours, :integer, default: 24
    field :requires_twilight, :boolean, default: false
    field :allows_twilight_addon, :boolean, default: true
    field :sort_order, :integer, default: 0
    field :active, :boolean, default: true
    field :metadata, :map, default: %{}

    has_many :add_ons, HomeShoots.Catalog.AddOn
    has_many :product_territory_rules, HomeShoots.Catalog.ProductTerritoryRule
    has_many :conditional_questions, HomeShoots.Catalog.ConditionalQuestion
    has_many :order_items, HomeShoots.Commerce.OrderItem

    timestamps(type: :utc_datetime)
  end

  @categories ~w(photography video virtual_staging drone 3d_tour floor_plan other)

  def categories, do: @categories

  @required_fields ~w(company_id name slug category base_price duration_minutes)a
  @optional_fields ~w(description deliverable_count turnaround_hours requires_twilight
                      allows_twilight_addon sort_order active metadata)a

  @doc false
  def changeset(product, attrs) do
    product
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:category, @categories)
    |> validate_number(:base_price, greater_than_or_equal_to: 0)
    |> validate_number(:duration_minutes, greater_than: 0)
    |> validate_number(:turnaround_hours, greater_than: 0)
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
end
