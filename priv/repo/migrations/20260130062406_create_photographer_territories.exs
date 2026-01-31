defmodule HomeShoots.Repo.Migrations.CreatePhotographerTerritories do
  use Ecto.Migration

  def change do
    create table(:photographer_territories, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :photographer_id, references(:photographers, type: :binary_id, on_delete: :delete_all), null: false
      add :territory_id, references(:territories, type: :binary_id, on_delete: :delete_all), null: false
      add :priority, :integer, null: false, default: 0
      add :is_backup, :boolean, null: false, default: false
      add :backup_delay_minutes, :integer, default: 60
      add :effective_from, :date
      add :effective_to, :date

      timestamps(type: :utc_datetime)
    end

    create unique_index(:photographer_territories, [:photographer_id, :territory_id])
    create index(:photographer_territories, [:territory_id, :priority], where: "is_backup = false")
  end
end
