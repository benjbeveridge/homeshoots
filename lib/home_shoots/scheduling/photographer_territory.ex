defmodule HomeShoots.Scheduling.PhotographerTerritory do
  @moduledoc """
  Many-to-many linking photographers to territories with priority info.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "photographer_territories" do
    belongs_to :company, Company
    belongs_to :photographer, HomeShoots.Accounts.Photographer
    belongs_to :territory, HomeShoots.Scheduling.Territory
    field :priority, :integer, default: 0
    field :is_backup, :boolean, default: false
    field :backup_delay_minutes, :integer, default: 60
    field :effective_from, :date
    field :effective_to, :date

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id photographer_id territory_id)a
  @optional_fields ~w(priority is_backup backup_delay_minutes effective_from effective_to)a

  @doc false
  def changeset(pt, attrs) do
    pt
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:priority, greater_than_or_equal_to: 0)
    |> validate_number(:backup_delay_minutes, greater_than_or_equal_to: 0)
    |> unique_constraint([:photographer_id, :territory_id])
  end
end
