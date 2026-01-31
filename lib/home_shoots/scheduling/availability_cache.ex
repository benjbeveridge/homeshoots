defmodule HomeShoots.Scheduling.AvailabilityCache do
  @moduledoc """
  Cached availability windows per photographer per day.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "availability_cache" do
    belongs_to :company, Company
    belongs_to :photographer, HomeShoots.Accounts.Photographer

    field :date, :date
    field :windows, :map
    field :blocked_windows, :map
    field :shoots_scheduled, :map
    field :last_synced_at, :utc_datetime
    field :calendar_sync_token, :string
    field :stale, :boolean, default: false

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id photographer_id date windows last_synced_at)a
  @optional_fields ~w(blocked_windows shoots_scheduled calendar_sync_token stale)a

  @doc false
  def changeset(cache, attrs) do
    cache
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> unique_constraint([:photographer_id, :date])
  end

  @doc """
  Marks the cache entry as stale.
  """
  def mark_stale(cache) do
    change(cache, stale: true)
  end
end
