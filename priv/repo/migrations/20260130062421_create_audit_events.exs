defmodule HomeShoots.Repo.Migrations.CreateAuditEvents do
  use Ecto.Migration

  def change do
    create table(:audit_events, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :event_type, :string, null: false
      add :entity_type, :string, null: false
      add :entity_id, :binary_id, null: false
      add :actor_id, :binary_id
      add :actor_type, :string, null: false
      add :changes, :map
      add :metadata, :map
      add :ip_address, :string
      add :user_agent, :text
      add :occurred_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:audit_events, [:entity_type, :entity_id, :occurred_at])
    create index(:audit_events, [:actor_id, :occurred_at], where: "actor_id IS NOT NULL")
    create index(:audit_events, [:event_type, :occurred_at])
  end
end
