defmodule HomeShoots.Repo.Migrations.CreateTerritories do
  use Ecto.Migration

  def change do
    create table(:territories, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :slug, :string, null: false
      add :description, :text
      add :boundaries, :map, null: false, default: %{}
      add :center_lat, :decimal, precision: 10, scale: 7, null: false
      add :center_lng, :decimal, precision: 10, scale: 7, null: false
      add :timezone, :string, null: false, default: "America/Denver"
      add :is_far_territory, :boolean, null: false, default: false
      add :is_extended, :boolean, null: false, default: false
      add :is_remote, :boolean, null: false, default: false
      add :minimum_notice_hours, :integer, null: false, default: 24
      add :active, :boolean, null: false, default: true
      add :sort_order, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create unique_index(:territories, [:name])
    create unique_index(:territories, [:slug])
  end
end
