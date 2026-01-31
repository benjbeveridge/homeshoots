defmodule HomeShoots.Repo.Migrations.CreateOrders do
  use Ecto.Migration

  def change do
    create table(:orders, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :order_number, :string, null: false
      add :client_id, references(:clients, type: :binary_id, on_delete: :restrict), null: false
      add :status, :string, null: false, default: "draft"
      add :property_address, :text, null: false
      add :property_city, :string, null: false
      add :property_state, :string, null: false
      add :property_zip, :string, null: false
      add :property_lat, :decimal, precision: 10, scale: 7
      add :property_lng, :decimal, precision: 10, scale: 7
      add :territory_id, references(:territories, type: :binary_id, on_delete: :nilify_all)
      add :subtotal, :decimal, precision: 12, scale: 2, null: false, default: 0
      add :adjustments_total, :decimal, precision: 12, scale: 2, null: false, default: 0
      add :total_amount, :decimal, precision: 12, scale: 2, null: false, default: 0
      add :deposit_amount, :decimal, precision: 12, scale: 2
      add :deposit_paid_at, :utc_datetime
      add :paid_at, :utc_datetime
      add :payment_method, :string
      add :payment_reference, :string
      add :pricing_snapshot, :map, null: false, default: %{}
      add :special_instructions, :text
      add :internal_notes, :text
      add :source, :string, default: "web"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:orders, [:order_number])
    create index(:orders, [:client_id])
    create index(:orders, [:status, :inserted_at], where: "status != 'cancelled'")
    create index(:orders, [:territory_id])
  end
end
