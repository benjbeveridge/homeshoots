defmodule HomeShoots.Repo.Migrations.CreateAddOns do
  use Ecto.Migration

  def change do
    create table(:add_ons, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :product_id, references(:products, type: :binary_id, on_delete: :nilify_all)
      add :name, :string, null: false
      add :slug, :string, null: false
      add :description, :text
      add :price, :decimal, precision: 10, scale: 2, null: false
      add :additional_duration, :integer, null: false, default: 0
      add :is_upsell, :boolean, null: false, default: false
      add :upsell_conditions, :map
      add :requires_products, {:array, :binary_id}
      add :incompatible_with, {:array, :binary_id}
      add :sort_order, :integer, null: false, default: 0
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:add_ons, [:slug])
    create index(:add_ons, [:product_id])
  end
end
