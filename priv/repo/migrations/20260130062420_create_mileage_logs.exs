defmodule HomeShoots.Repo.Migrations.CreateMileageLogs do
  use Ecto.Migration

  def change do
    create table(:mileage_logs, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :shoot_id, references(:shoots, type: :binary_id, on_delete: :nilify_all)
      add :photographer_id, references(:photographers, type: :binary_id, on_delete: :delete_all), null: false
      add :date, :date, null: false
      add :start_location, :map, null: false
      add :end_location, :map, null: false
      add :waypoints, :map
      add :miles, :decimal, precision: 10, scale: 2, null: false
      add :route_data, :map
      add :source, :string, null: false
      add :verified, :boolean, null: false, default: false
      add :verified_by_id, references(:users, type: :binary_id)
      add :verified_at, :utc_datetime
      add :notes, :text

      timestamps(type: :utc_datetime)
    end

    create index(:mileage_logs, [:photographer_id, :date])
    create index(:mileage_logs, [:shoot_id])
  end
end
