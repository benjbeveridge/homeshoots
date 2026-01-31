defmodule HomeShoots.Scheduling.TerritoryFlag do
  @moduledoc """
  Alerts/warnings for specific territories (e.g., 4x4 required, drone app needed).
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "territory_flags" do
    belongs_to :company, Company
    belongs_to :territory, HomeShoots.Scheduling.Territory
    field :flag_type, :string
    field :title, :string
    field :message, :string
    field :severity, :string, default: "info"
    field :active, :boolean, default: true

    timestamps(type: :utc_datetime)
  end

  @flag_types ~w(4x4_required drone_app_needed permit_required weather_advisory other)
  @severities ~w(info warning critical)

  def flag_types, do: @flag_types
  def severities, do: @severities

  @required_fields ~w(company_id territory_id flag_type title message)a
  @optional_fields ~w(severity active)a

  @doc false
  def changeset(flag, attrs) do
    flag
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:flag_type, @flag_types)
    |> validate_inclusion(:severity, @severities)
  end
end
