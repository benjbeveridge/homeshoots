defmodule HomeShoots.Repo.Migrations.CreateClients do
  use Ecto.Migration

  def change do
    create table(:clients, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :company_name, :string
      add :license_number, :string
      add :billing_email, :string
      add :billing_address, :map
      add :preferred_territories, {:array, :binary_id}
      add :total_orders, :integer, null: false, default: 0
      add :total_spent, :decimal, precision: 12, scale: 2, null: false, default: 0
      add :first_order_at, :utc_datetime
      add :notes, :text

      timestamps(type: :utc_datetime)
    end

    create unique_index(:clients, [:user_id])
  end
end
