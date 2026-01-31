defmodule HomeShoots.Operations.MileageLog do
  @moduledoc """
  Actual miles driven for payroll.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "mileage_logs" do
    belongs_to :company, Company
    belongs_to :shoot, HomeShoots.Scheduling.Shoot
    belongs_to :photographer, HomeShoots.Accounts.Photographer
    belongs_to :verified_by, HomeShoots.Accounts.User
    field :date, :date
    field :start_location, :map
    field :end_location, :map
    field :waypoints, :map
    field :miles, :decimal
    field :route_data, :map
    field :source, :string
    field :verified, :boolean, default: false
    field :verified_at, :utc_datetime
    field :notes, :string

    timestamps(type: :utc_datetime)
  end

  @sources ~w(google_routes manual gps)

  def sources, do: @sources

  @required_fields ~w(company_id photographer_id date start_location end_location miles source)a
  @optional_fields ~w(shoot_id waypoints route_data verified verified_by_id verified_at notes)a

  @doc false
  def changeset(log, attrs) do
    log
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:source, @sources)
    |> validate_number(:miles, greater_than_or_equal_to: 0)
  end

  @doc """
  Changeset for verifying a mileage log.
  """
  def verify_changeset(log, user_id) do
    log
    |> change(verified: true, verified_by_id: user_id, verified_at: DateTime.utc_now())
  end
end
