defmodule HomeShoots.Repo.Migrations.CreateProducts do
  use Ecto.Migration

  def change do
    create table(:products, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :slug, :string, null: false
      add :description, :text
      add :category, :string, null: false
      add :base_price, :decimal, precision: 10, scale: 2, null: false
      add :duration_minutes, :integer, null: false
      add :deliverable_count, :integer
      add :turnaround_hours, :integer, null: false, default: 24
      add :requires_twilight, :boolean, null: false, default: false
      add :allows_twilight_addon, :boolean, null: false, default: true
      add :sort_order, :integer, null: false, default: 0
      add :active, :boolean, null: false, default: true
      add :metadata, :map, null: false, default: %{}

      timestamps(type: :utc_datetime)
    end

    create unique_index(:products, [:slug])
    create index(:products, [:category], where: "active = true")
  end
end
