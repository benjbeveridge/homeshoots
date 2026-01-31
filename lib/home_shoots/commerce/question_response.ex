defmodule HomeShoots.Commerce.QuestionResponse do
  @moduledoc """
  Customer answers to conditional questions.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "question_responses" do
    belongs_to :company, Company
    belongs_to :order, HomeShoots.Commerce.Order
    belongs_to :question, HomeShoots.Catalog.ConditionalQuestion
    field :response_value, :string
    field :response_options, :map
    field :file_urls, {:array, :string}

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id order_id question_id)a
  @optional_fields ~w(response_value response_options file_urls)a

  @doc false
  def changeset(response, attrs) do
    response
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> unique_constraint([:order_id, :question_id])
  end
end
