defmodule HomeShoots.Scheduling.Assignment do
  @moduledoc """
  Photographer assignment to a shoot.
  Tracks assignment history for reassignments.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "assignments" do
    belongs_to :company, Company
    belongs_to :shoot, HomeShoots.Scheduling.Shoot
    belongs_to :photographer, HomeShoots.Accounts.Photographer

    field :role, :string, default: "primary"
    field :status, :string, default: "pending"
    field :assigned_at, :utc_datetime
    field :accepted_at, :utc_datetime
    field :declined_at, :utc_datetime
    field :decline_reason, :string
    field :assignment_source, :string
    field :assignment_metadata, :map

    timestamps(type: :utc_datetime)
  end

  @roles ~w(primary backup reassigned)
  @statuses ~w(pending accepted declined completed)
  @sources ~w(auto manual reassignment)

  def roles, do: @roles
  def statuses, do: @statuses
  def sources, do: @sources

  @required_fields ~w(company_id shoot_id photographer_id assigned_at assignment_source)a
  @optional_fields ~w(role status accepted_at declined_at decline_reason assignment_metadata)a

  @doc false
  def changeset(assignment, attrs) do
    assignment
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:role, @roles)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:assignment_source, @sources)
  end

  @doc """
  Changeset for accepting an assignment.
  """
  def accept_changeset(assignment) do
    assignment
    |> change(status: "accepted", accepted_at: DateTime.utc_now())
  end

  @doc """
  Changeset for declining an assignment.
  """
  def decline_changeset(assignment, reason) do
    assignment
    |> change(status: "declined", declined_at: DateTime.utc_now(), decline_reason: reason)
  end
end
