defmodule HomeShoots.Repo.Migrations.CreateOrderItems do
  use Ecto.Migration

  def change do
    create table(:order_items, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :order_id, references(:orders, type: :binary_id, on_delete: :delete_all), null: false
      add :product_id, references(:products, type: :binary_id, on_delete: :nilify_all)
      add :add_on_id, references(:add_ons, type: :binary_id, on_delete: :nilify_all)
      add :name, :string, null: false
      add :quantity, :integer, null: false, default: 1
      add :unit_price, :decimal, precision: 10, scale: 2, null: false
      add :line_total, :decimal, precision: 10, scale: 2, null: false
      add :duration_minutes, :integer, null: false, default: 0
      add :sort_order, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create index(:order_items, [:order_id])
    create constraint(:order_items, :has_item, check: "product_id IS NOT NULL OR add_on_id IS NOT NULL")
  end
end
