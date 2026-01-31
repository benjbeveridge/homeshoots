defmodule HomeShoots.Repo.Migrations.CreatePricingAdjustments do
  use Ecto.Migration

  def change do
    create table(:pricing_adjustments, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :policy_id, references(:pricing_policies, type: :binary_id, on_delete: :delete_all)
      add :name, :string, null: false
      add :adjustment_type, :string, null: false
      add :conditions, :map, null: false
      add :modifier_type, :string, null: false
      add :modifier_value, :decimal, precision: 10, scale: 2, null: false
      add :min_amount, :decimal, precision: 10, scale: 2
      add :max_amount, :decimal, precision: 10, scale: 2
      add :priority, :integer, null: false, default: 0
      add :stackable, :boolean, null: false, default: true
      add :description, :text
      add :internal_notes, :text
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create index(:pricing_adjustments, [:adjustment_type], where: "active = true")
    create index(:pricing_adjustments, [:policy_id])
  end
end
