defmodule HomeShoots.Repo.Migrations.CreateAssignments do
  use Ecto.Migration

  def change do
    create table(:assignments, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :shoot_id, references(:shoots, type: :binary_id, on_delete: :delete_all), null: false
      add :photographer_id, references(:photographers, type: :binary_id, on_delete: :delete_all), null: false
      add :role, :string, null: false, default: "primary"
      add :status, :string, null: false, default: "pending"
      add :assigned_at, :utc_datetime, null: false
      add :accepted_at, :utc_datetime
      add :declined_at, :utc_datetime
      add :decline_reason, :text
      add :assignment_source, :string, null: false
      add :assignment_metadata, :map

      timestamps(type: :utc_datetime)
    end

    create index(:assignments, [:shoot_id])
    create index(:assignments, [:photographer_id, :assigned_at])
    create index(:assignments, [:shoot_id, :role], where: "status = 'accepted'")
  end
end
