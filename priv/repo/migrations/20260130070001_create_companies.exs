defmodule HomeShoots.Repo.Migrations.CreateCompanies do
  use Ecto.Migration

  def change do
    create table(:companies, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :slug, :string, null: false
      add :subdomain, :string
      add :logo_url, :string
      add :primary_color, :string, default: "#3B82F6"
      add :timezone, :string, default: "America/Denver"
      add :settings, :map, default: %{}
      add :active, :boolean, null: false, default: true
      add :subscription_status, :string, null: false, default: "trial"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:companies, [:slug])
    create unique_index(:companies, [:subdomain], where: "subdomain IS NOT NULL")
    create index(:companies, [:active])
  end
end
