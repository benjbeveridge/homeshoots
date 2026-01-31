defmodule HomeShoots.Scheduling do
  @moduledoc """
  The Scheduling context.
  Manages territories, shoots, assignments, and availability.
  All operations are scoped to a company for multi-tenancy.
  """

  import Ecto.Query, warn: false
  alias HomeShoots.Repo

  alias HomeShoots.Accounts.Scope

  alias HomeShoots.Scheduling.{
    Territory,
    TerritoryFlag,
    PhotographerTerritory,
    Shoot,
    Assignment,
    AvailabilityCache
  }

  # Territories

  def list_territories(%Scope{} = scope) do
    Territory
    |> where([t], t.company_id == ^Scope.company_id!(scope))
    |> where([t], t.active == true)
    |> order_by([t], t.sort_order)
    |> Repo.all()
  end

  def get_territory!(%Scope{} = scope, id) do
    Territory
    |> where([t], t.company_id == ^Scope.company_id!(scope) and t.id == ^id)
    |> Repo.one!()
  end

  def get_territory(%Scope{} = scope, id) do
    Territory
    |> where([t], t.company_id == ^Scope.company_id!(scope) and t.id == ^id)
    |> Repo.one()
  end

  @doc """
  Gets a territory by ID without scope checking.

  **Internal use only** - for modules like SlotFinder and PriceCalculator
  where the territory_id has already been validated to be within the
  correct company context.
  """
  def get_territory_by_id(id) do
    Repo.get(Territory, id)
  end

  def get_territory_by_slug(%Scope{} = scope, slug) do
    Territory
    |> where([t], t.company_id == ^Scope.company_id!(scope) and t.slug == ^slug)
    |> Repo.one()
  end

  def create_territory(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %Territory{}
    |> Territory.changeset(attrs)
    |> Repo.insert()
  end

  def update_territory(%Territory{} = territory, attrs) do
    territory
    |> Territory.changeset(attrs)
    |> Repo.update()
  end

  def delete_territory(%Territory{} = territory) do
    Repo.delete(territory)
  end

  def change_territory(%Territory{} = territory, attrs \\ %{}) do
    Territory.changeset(territory, attrs)
  end

  # Territory Flags

  def list_territory_flags(%Scope{} = scope, territory_id) do
    TerritoryFlag
    |> where([f], f.company_id == ^Scope.company_id!(scope))
    |> where([f], f.territory_id == ^territory_id and f.active == true)
    |> Repo.all()
  end

  def create_territory_flag(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %TerritoryFlag{}
    |> TerritoryFlag.changeset(attrs)
    |> Repo.insert()
  end

  # Photographer Territories

  def assign_photographer_to_territory(%Scope{} = scope, photographer_id, territory_id, opts \\ []) do
    attrs = %{
      company_id: Scope.company_id!(scope),
      photographer_id: photographer_id,
      territory_id: territory_id,
      priority: Keyword.get(opts, :priority, 0),
      is_backup: Keyword.get(opts, :is_backup, false),
      backup_delay_minutes: Keyword.get(opts, :backup_delay_minutes, 60)
    }

    %PhotographerTerritory{}
    |> PhotographerTerritory.changeset(attrs)
    |> Repo.insert()
  end

  def list_photographers_for_territory(%Scope{} = scope, territory_id) do
    PhotographerTerritory
    |> where([pt], pt.company_id == ^Scope.company_id!(scope))
    |> where([pt], pt.territory_id == ^territory_id)
    |> order_by([pt], [pt.is_backup, pt.priority])
    |> preload(:photographer)
    |> Repo.all()
  end

  # Shoots

  def list_shoots(%Scope{} = scope, opts \\ []) do
    Shoot
    |> where([s], s.company_id == ^Scope.company_id!(scope))
    |> filter_shoots(opts)
    |> preload([:order, :photographer, :territory])
    |> Repo.all()
  end

  defp filter_shoots(query, opts) do
    Enum.reduce(opts, query, fn
      {:status, status}, q -> where(q, [s], s.status == ^status)
      {:photographer_id, id}, q -> where(q, [s], s.photographer_id == ^id)
      {:territory_id, id}, q -> where(q, [s], s.territory_id == ^id)
      {:date, date}, q -> where(q, [s], s.scheduled_date == ^date)
      {:date_range, {from, to}}, q -> where(q, [s], s.scheduled_date >= ^from and s.scheduled_date <= ^to)
      _, q -> q
    end)
  end

  def get_shoot!(%Scope{} = scope, id) do
    Shoot
    |> where([s], s.company_id == ^Scope.company_id!(scope) and s.id == ^id)
    |> Repo.one!()
    |> Repo.preload([:order, :photographer, :territory])
  end

  def create_shoot(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %Shoot{}
    |> Shoot.changeset(attrs)
    |> Repo.insert()
  end

  def update_shoot(%Shoot{} = shoot, attrs) do
    shoot
    |> Shoot.changeset(attrs)
    |> Repo.update()
  end

  def schedule_shoot(%Shoot{} = shoot, attrs) do
    shoot
    |> Shoot.schedule_changeset(attrs)
    |> Repo.update()
  end

  def change_shoot(%Shoot{} = shoot, attrs \\ %{}) do
    Shoot.changeset(shoot, attrs)
  end

  # Assignments

  def create_assignment(%Scope{} = scope, attrs \\ %{}) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %Assignment{}
    |> Assignment.changeset(attrs)
    |> Repo.insert()
  end

  def accept_assignment(%Assignment{} = assignment) do
    assignment
    |> Assignment.accept_changeset()
    |> Repo.update()
  end

  def decline_assignment(%Assignment{} = assignment, reason) do
    assignment
    |> Assignment.decline_changeset(reason)
    |> Repo.update()
  end

  # Availability Cache

  def get_availability(%Scope{} = scope, photographer_id, date) do
    AvailabilityCache
    |> where([a], a.company_id == ^Scope.company_id!(scope))
    |> where([a], a.photographer_id == ^photographer_id and a.date == ^date)
    |> Repo.one()
  end

  def upsert_availability(%Scope{} = scope, attrs) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %AvailabilityCache{}
    |> AvailabilityCache.changeset(attrs)
    |> Repo.insert(
      on_conflict: {:replace, [:windows, :blocked_windows, :shoots_scheduled, :last_synced_at, :stale]},
      conflict_target: [:photographer_id, :date]
    )
  end

  def mark_availability_stale(%Scope{} = scope, photographer_id) do
    from(a in AvailabilityCache,
      where: a.company_id == ^Scope.company_id!(scope) and a.photographer_id == ^photographer_id
    )
    |> Repo.update_all(set: [stale: true])
  end

  # Photographer Shoot Queries

  @doc """
  List shoots for a photographer on a specific date.
  """
  def list_shoots_for_photographer(%Scope{} = scope, photographer_id, date) do
    Shoot
    |> where([s], s.company_id == ^Scope.company_id!(scope))
    |> where([s], s.photographer_id == ^photographer_id)
    |> where([s], s.scheduled_date == ^date)
    |> where([s], s.status not in ["cancelled", "rescheduled"])
    |> order_by([s], s.scheduled_time)
    |> preload([:order, :territory])
    |> Repo.all()
  end

  @doc """
  List shoots for a photographer within a date range.
  """
  def list_shoots_for_photographer_range(%Scope{} = scope, photographer_id, start_date, end_date) do
    Shoot
    |> where([s], s.company_id == ^Scope.company_id!(scope))
    |> where([s], s.photographer_id == ^photographer_id)
    |> where([s], s.scheduled_date >= ^start_date and s.scheduled_date <= ^end_date)
    |> where([s], s.status not in ["cancelled", "rescheduled"])
    |> order_by([s], [s.scheduled_date, s.scheduled_time])
    |> preload([:order, :territory])
    |> Repo.all()
  end

  @doc """
  List recent completed/in-progress shoots for a photographer.
  """
  def list_recent_shoots_for_photographer(%Scope{} = scope, photographer_id, limit \\ 10) do
    Shoot
    |> where([s], s.company_id == ^Scope.company_id!(scope))
    |> where([s], s.photographer_id == ^photographer_id)
    |> where([s], s.status in ["completed", "in_progress"])
    |> order_by([s], [desc: s.scheduled_date, desc: s.scheduled_time])
    |> limit(^limit)
    |> preload([:order, :territory])
    |> Repo.all()
  end

  @doc """
  Update a shoot's status.
  """
  def update_shoot_status(%Scope{} = scope, shoot_id, status) do
    shoot = get_shoot!(scope, shoot_id)

    attrs = %{status: status}
    attrs = case status do
      "in_progress" -> Map.put(attrs, :started_at, DateTime.utc_now())
      "completed" -> Map.put(attrs, :completed_at, DateTime.utc_now())
      "cancelled" -> Map.put(attrs, :cancelled_at, DateTime.utc_now())
      _ -> attrs
    end

    shoot
    |> Shoot.changeset(attrs)
    |> Repo.update()
  end
end
