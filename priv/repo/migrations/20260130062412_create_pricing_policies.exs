defmodule HomeShoots.Repo.Migrations.CreatePricingPolicies do
  use Ecto.Migration

  def change do
    create table(:pricing_policies, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :product_id, references(:products, type: :binary_id, on_delete: :delete_all)
      add :territory_id, references(:territories, type: :binary_id, on_delete: :delete_all)
      add :base_price, :decimal, precision: 10, scale: 2
      add :effective_from, :date, null: false
      add :effective_to, :date
      add :priority, :integer, null: false, default: 0
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create index(:pricing_policies, [:product_id, :territory_id, :effective_from, :effective_to], where: "active = true")
  end
end
