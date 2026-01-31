defmodule HomeShoots.Catalog.ConditionalQuestion do
  @moduledoc """
  Dynamic questions shown based on product/add-on selection.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "conditional_questions" do
    belongs_to :company, Company
    belongs_to :product, HomeShoots.Catalog.Product
    belongs_to :add_on, HomeShoots.Catalog.AddOn
    field :question_text, :string
    field :help_text, :string
    field :question_type, :string
    field :options, :map
    field :placeholder, :string
    field :validation, :map
    field :required, :boolean, default: false
    field :condition_logic, :map
    field :sort_order, :integer, default: 0
    field :active, :boolean, default: true

    has_many :question_responses, HomeShoots.Commerce.QuestionResponse, foreign_key: :question_id

    timestamps(type: :utc_datetime)
  end

  @question_types ~w(text textarea select multi_select url file number date)

  def question_types, do: @question_types

  @required_fields ~w(company_id question_text question_type)a
  @optional_fields ~w(product_id add_on_id help_text options placeholder validation
                      required condition_logic sort_order active)a

  @doc false
  def changeset(question, attrs) do
    question
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:question_type, @question_types)
  end
end
