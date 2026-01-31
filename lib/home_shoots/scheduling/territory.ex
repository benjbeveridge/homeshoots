defmodule HomeShoots.Scheduling.Territory do
  @moduledoc """
  Geographic service area.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "territories" do
    belongs_to :company, Company
    field :name, :string
    field :slug, :string
    field :description, :string
    field :boundaries, :map, default: %{}
    field :center_lat, :decimal
    field :center_lng, :decimal
    field :timezone, :string, default: "America/Denver"
    field :is_far_territory, :boolean, default: false
    field :is_extended, :boolean, default: false
    field :is_remote, :boolean, default: false
    field :minimum_notice_hours, :integer, default: 24
    field :active, :boolean, default: true
    field :sort_order, :integer, default: 0

    has_many :territory_flags, HomeShoots.Scheduling.TerritoryFlag
    has_many :photographer_territories, HomeShoots.Scheduling.PhotographerTerritory
    has_many :photographers, through: [:photographer_territories, :photographer]
    has_many :shoots, HomeShoots.Scheduling.Shoot
    has_many :orders, HomeShoots.Commerce.Order

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id name slug center_lat center_lng)a
  @optional_fields ~w(description boundaries timezone is_far_territory is_extended
                      is_remote minimum_notice_hours active sort_order)a

  @doc false
  def changeset(territory, attrs) do
    territory
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:center_lat, greater_than_or_equal_to: -90, less_than_or_equal_to: 90)
    |> validate_number(:center_lng, greater_than_or_equal_to: -180, less_than_or_equal_to: 180)
    |> validate_number(:minimum_notice_hours, greater_than_or_equal_to: 0)
    |> unique_constraint([:company_id, :name])
    |> unique_constraint([:company_id, :slug])
    |> generate_slug()
  end

  defp generate_slug(changeset) do
    case get_change(changeset, :name) do
      nil -> changeset
      name ->
        slug = name |> String.downcase() |> String.replace(~r/[^a-z0-9]+/, "-") |> String.trim("-")
        put_change(changeset, :slug, slug)
    end
  end

  @doc """
  Returns the territory type label.
  """
  def type_label(%__MODULE__{is_remote: true}), do: "Remote"
  def type_label(%__MODULE__{is_far_territory: true}), do: "Far"
  def type_label(%__MODULE__{is_extended: true}), do: "Extended"
  def type_label(_), do: "Local"
end
