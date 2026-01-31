defmodule HomeShoots.Repo.Migrations.CreateProductTerritoryRules do
  use Ecto.Migration

  def change do
    create table(:product_territory_rules, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :product_id, references(:products, type: :binary_id, on_delete: :delete_all), null: false
      add :territory_id, references(:territories, type: :binary_id, on_delete: :delete_all), null: false
      add :available, :boolean, null: false, default: true
      add :price_modifier, :decimal, precision: 10, scale: 2, null: false, default: 0
      add :price_modifier_percent, :decimal, precision: 5, scale: 2
      add :minimum_notice_hours, :integer
      add :notes, :text

      timestamps(type: :utc_datetime)
    end

    create unique_index(:product_territory_rules, [:product_id, :territory_id])
  end
end
