defmodule HomeShoots.Repo.Migrations.CreatePhotographers do
  use Ecto.Migration

  def change do
    create table(:photographers, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :hourly_rate, :decimal, precision: 10, scale: 2, null: false
      add :per_mile_rate, :decimal, precision: 10, scale: 4, null: false
      add :vehicle_type, :string
      add :equipment_notes, :text
      add :max_daily_shoots, :integer, default: 8
      add :preferred_start_time, :time, default: fragment("'09:00:00'")
      add :google_calendar_id, :string
      add :google_refresh_token, :text
      add :google_token_expires_at, :utc_datetime
      add :business_hours, :map, null: false, default: %{}
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:photographers, [:user_id])
  end
end
