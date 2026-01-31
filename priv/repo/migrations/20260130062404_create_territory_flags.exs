defmodule HomeShoots.Repo.Migrations.CreateTerritoryFlags do
  use Ecto.Migration

  def change do
    create table(:territory_flags, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :territory_id, references(:territories, type: :binary_id, on_delete: :delete_all), null: false
      add :flag_type, :string, null: false
      add :title, :string, null: false
      add :message, :text, null: false
      add :severity, :string, null: false, default: "info"
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create index(:territory_flags, [:territory_id])
    create index(:territory_flags, [:territory_id, :flag_type], where: "active = true")
  end
end
