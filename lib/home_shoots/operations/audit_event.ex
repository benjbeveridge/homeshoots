defmodule HomeShoots.Operations.AuditEvent do
  @moduledoc """
  System-wide audit trail.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "audit_events" do
    belongs_to :company, Company
    field :event_type, :string
    field :entity_type, :string
    field :entity_id, :binary_id
    field :actor_id, :binary_id
    field :actor_type, :string
    field :changes, :map
    field :metadata, :map
    field :ip_address, :string
    field :user_agent, :string
    field :occurred_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  @actor_types ~w(user system webhook)

  def actor_types, do: @actor_types

  @required_fields ~w(company_id event_type entity_type entity_id actor_type occurred_at)a
  @optional_fields ~w(actor_id changes metadata ip_address user_agent)a

  @doc false
  def changeset(event, attrs) do
    event
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:actor_type, @actor_types)
  end

  @doc """
  Creates an audit event for an entity change.
  """
  def create(company_id, event_type, entity_type, entity_id, actor_type, actor_id \\ nil, opts \\ []) do
    %__MODULE__{
      company_id: company_id,
      event_type: event_type,
      entity_type: entity_type,
      entity_id: entity_id,
      actor_type: actor_type,
      actor_id: actor_id,
      changes: Keyword.get(opts, :changes),
      metadata: Keyword.get(opts, :metadata),
      ip_address: Keyword.get(opts, :ip_address),
      user_agent: Keyword.get(opts, :user_agent),
      occurred_at: DateTime.utc_now()
    }
  end
end
