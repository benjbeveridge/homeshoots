defmodule HomeShoots.Repo.Migrations.CreateShoots do
  use Ecto.Migration

  def change do
    create table(:shoots, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :order_id, references(:orders, type: :binary_id, on_delete: :delete_all), null: false
      add :photographer_id, references(:photographers, type: :binary_id, on_delete: :nilify_all)
      add :territory_id, references(:territories, type: :binary_id, on_delete: :restrict), null: false
      add :scheduled_date, :date
      add :scheduled_time, :time
      add :scheduled_at, :utc_datetime
      add :duration_minutes, :integer, null: false
      add :address, :text, null: false
      add :latitude, :decimal, precision: 10, scale: 7, null: false
      add :longitude, :decimal, precision: 10, scale: 7, null: false
      add :booking_mode, :string, null: false
      add :flexibility_constraint, :map
      add :is_twilight, :boolean, null: false, default: false
      add :sunset_time, :time
      add :twilight_window_start, :time
      add :twilight_window_end, :time
      add :status, :string, null: false, default: "unscheduled"
      add :confirmation_sent_at, :utc_datetime
      add :confirmed_at, :utc_datetime
      add :started_at, :utc_datetime
      add :completed_at, :utc_datetime
      add :cancelled_at, :utc_datetime
      add :cancellation_reason, :text
      add :rescheduled_from_id, references(:shoots, type: :binary_id, on_delete: :nilify_all)
      add :reschedule_count, :integer, null: false, default: 0
      add :assignment_explanation, :map
      add :google_calendar_event_id, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:shoots, [:order_id])
    create index(:shoots, [:photographer_id, :scheduled_date], where: "status NOT IN ('cancelled')")
    create index(:shoots, [:territory_id, :scheduled_date])
    create index(:shoots, [:status, :scheduled_at])
    create index(:shoots, [:booking_mode, :inserted_at], where: "status = 'unscheduled'")
  end
end
