defmodule HomeShoots.Repo.Migrations.CreateQuestionResponses do
  use Ecto.Migration

  def change do
    create table(:question_responses, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :order_id, references(:orders, type: :binary_id, on_delete: :delete_all), null: false
      add :question_id, references(:conditional_questions, type: :binary_id, on_delete: :delete_all), null: false
      add :response_value, :text
      add :response_options, :map
      add :file_urls, {:array, :string}

      timestamps(type: :utc_datetime)
    end

    create index(:question_responses, [:order_id])
    create unique_index(:question_responses, [:order_id, :question_id])
  end
end
