defmodule HomeShoots.Accounts.Client do
  @moduledoc """
  Schema for client (customer) profiles.
  Typically real estate agents booking photography services.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.{User, Company}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "clients" do
    belongs_to :company, Company
    belongs_to :user, User
    field :company_name, :string
    field :license_number, :string
    field :billing_email, :string
    field :billing_address, :map
    field :preferred_territories, {:array, :binary_id}
    field :total_orders, :integer, default: 0
    field :total_spent, :decimal, default: Decimal.new(0)
    field :first_order_at, :utc_datetime
    field :notes, :string

    has_many :orders, HomeShoots.Commerce.Order

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id user_id)a
  @optional_fields ~w(company_name license_number billing_email billing_address
                      preferred_territories total_orders total_spent first_order_at notes)a

  @doc false
  def changeset(client, attrs) do
    client
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_format(:billing_email, ~r/^[^@,;\s]+@[^@,;\s]+$/, message: "must be a valid email")
    |> unique_constraint(:user_id)
  end

  @doc """
  Returns true if this is the client's first order.
  """
  def first_order?(%__MODULE__{first_order_at: nil}), do: true
  def first_order?(_), do: false
end
