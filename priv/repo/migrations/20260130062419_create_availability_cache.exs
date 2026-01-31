defmodule HomeShoots.Repo.Migrations.CreateAvailabilityCache do
  use Ecto.Migration

  def change do
    create table(:availability_cache, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :photographer_id, references(:photographers, type: :binary_id, on_delete: :delete_all), null: false
      add :date, :date, null: false
      add :windows, :map, null: false
      add :blocked_windows, :map
      add :shoots_scheduled, :map
      add :last_synced_at, :utc_datetime, null: false
      add :calendar_sync_token, :string
      add :stale, :boolean, null: false, default: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:availability_cache, [:photographer_id, :date])
    create index(:availability_cache, [:photographer_id], where: "stale = true")
  end
end
