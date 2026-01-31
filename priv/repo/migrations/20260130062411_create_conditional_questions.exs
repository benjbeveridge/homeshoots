defmodule HomeShoots.Repo.Migrations.CreateConditionalQuestions do
  use Ecto.Migration

  def change do
    create table(:conditional_questions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :product_id, references(:products, type: :binary_id, on_delete: :nilify_all)
      add :add_on_id, references(:add_ons, type: :binary_id, on_delete: :nilify_all)
      add :question_text, :text, null: false
      add :help_text, :text
      add :question_type, :string, null: false
      add :options, :map
      add :placeholder, :string
      add :validation, :map
      add :required, :boolean, null: false, default: false
      add :condition_logic, :map
      add :sort_order, :integer, null: false, default: 0
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create index(:conditional_questions, [:product_id])
    create index(:conditional_questions, [:add_on_id])
  end
end
