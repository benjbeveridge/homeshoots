defmodule HomeShoots.Operations do
  @moduledoc """
  The Operations context.
  Manages mileage logs and audit events.
  All operations are scoped to a company for multi-tenancy.
  """

  import Ecto.Query, warn: false
  alias HomeShoots.Repo

  alias HomeShoots.Accounts.Scope
  alias HomeShoots.Operations.{MileageLog, AuditEvent}

  # Mileage Logs

  def list_mileage_logs(%Scope{} = scope, opts \\ []) do
    MileageLog
    |> where([m], m.company_id == ^Scope.company_id!(scope))
    |> filter_mileage_logs(opts)
    |> order_by([m], desc: m.date)
    |> Repo.all()
  end

  defp filter_mileage_logs(query, opts) do
    Enum.reduce(opts, query, fn
      {:photographer_id, id}, q -> where(q, [m], m.photographer_id == ^id)
      {:date_range, {from, to}}, q -> where(q, [m], m.date >= ^from and m.date <= ^to)
      {:verified, val}, q -> where(q, [m], m.verified == ^val)
      _, q -> q
    end)
  end

  def get_mileage_log!(%Scope{} = scope, id) do
    MileageLog
    |> where([m], m.company_id == ^Scope.company_id!(scope) and m.id == ^id)
    |> Repo.one!()
  end

  def get_mileage_log(%Scope{} = scope, id) do
    MileageLog
    |> where([m], m.company_id == ^Scope.company_id!(scope) and m.id == ^id)
    |> Repo.one()
  end

  def create_mileage_log(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %MileageLog{}
    |> MileageLog.changeset(attrs)
    |> Repo.insert()
  end

  def update_mileage_log(%MileageLog{} = log, attrs) do
    log
    |> MileageLog.changeset(attrs)
    |> Repo.update()
  end

  def verify_mileage_log(%MileageLog{} = log, user_id) do
    log
    |> MileageLog.verify_changeset(user_id)
    |> Repo.update()
  end

  def total_miles_for_photographer(%Scope{} = scope, photographer_id, date_range) do
    {from_date, to_date} = date_range

    MileageLog
    |> where([m], m.company_id == ^Scope.company_id!(scope))
    |> where([m], m.photographer_id == ^photographer_id)
    |> where([m], m.date >= ^from_date and m.date <= ^to_date)
    |> select([m], sum(m.miles))
    |> Repo.one()
    |> Kernel.||(Decimal.new(0))
  end

  # Audit Events

  def list_audit_events(%Scope{} = scope, opts \\ []) do
    AuditEvent
    |> where([a], a.company_id == ^Scope.company_id!(scope))
    |> filter_audit_events(opts)
    |> order_by([a], desc: a.occurred_at)
    |> limit(100)
    |> Repo.all()
  end

  defp filter_audit_events(query, opts) do
    Enum.reduce(opts, query, fn
      {:entity_type, type}, q -> where(q, [a], a.entity_type == ^type)
      {:entity_id, id}, q -> where(q, [a], a.entity_id == ^id)
      {:event_type, type}, q -> where(q, [a], a.event_type == ^type)
      {:actor_id, id}, q -> where(q, [a], a.actor_id == ^id)
      _, q -> q
    end)
  end

  def create_audit_event(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %AuditEvent{}
    |> AuditEvent.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Records an audit event for an entity change.
  """
  def audit(%Scope{} = scope, event_type, entity_type, entity_id, actor_type, actor_id \\ nil, opts \\ []) do
    attrs = %{
      company_id: Scope.company_id!(scope),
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

    %AuditEvent{}
    |> AuditEvent.changeset(attrs)
    |> Repo.insert()
  end
end
