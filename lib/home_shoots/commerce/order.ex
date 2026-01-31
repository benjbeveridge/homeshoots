defmodule HomeShoots.Commerce.Order do
  @moduledoc """
  Customer orders containing one or more items.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "orders" do
    belongs_to :company, Company
    belongs_to :client, HomeShoots.Accounts.Client
    belongs_to :territory, HomeShoots.Scheduling.Territory
    field :order_number, :string
    field :status, :string, default: "draft"
    field :property_address, :string
    field :property_city, :string
    field :property_state, :string
    field :property_zip, :string
    field :property_lat, :decimal
    field :property_lng, :decimal
    field :subtotal, :decimal, default: Decimal.new(0)
    field :adjustments_total, :decimal, default: Decimal.new(0)
    field :total_amount, :decimal, default: Decimal.new(0)
    field :deposit_amount, :decimal
    field :deposit_paid_at, :utc_datetime
    field :paid_at, :utc_datetime
    field :payment_method, :string
    field :payment_reference, :string
    field :pricing_snapshot, :map, default: %{}
    field :special_instructions, :string
    field :internal_notes, :string
    field :source, :string, default: "web"

    has_many :order_items, HomeShoots.Commerce.OrderItem
    has_many :question_responses, HomeShoots.Commerce.QuestionResponse
    has_one :shoot, HomeShoots.Scheduling.Shoot

    timestamps(type: :utc_datetime)
  end

  @statuses ~w(draft pending confirmed completed cancelled)
  @sources ~w(web phone api)

  def statuses, do: @statuses
  def sources, do: @sources

  @required_fields ~w(company_id client_id order_number property_address property_city property_state property_zip)a
  @optional_fields ~w(territory_id status property_lat property_lng subtotal adjustments_total
                      total_amount deposit_amount deposit_paid_at paid_at payment_method
                      payment_reference pricing_snapshot special_instructions internal_notes source)a

  @doc false
  def changeset(order, attrs) do
    order
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:source, @sources)
    |> unique_constraint([:company_id, :order_number])
  end

  @doc """
  Generates a unique order number.
  """
  def generate_order_number do
    date = Date.utc_today()
    random = :rand.uniform(9999) |> Integer.to_string() |> String.pad_leading(4, "0")
    "HS-#{date.year}#{String.pad_leading(Integer.to_string(date.month), 2, "0")}#{String.pad_leading(Integer.to_string(date.day), 2, "0")}-#{random}"
  end

  @doc """
  Returns the full property address.
  """
  def full_address(%__MODULE__{} = order) do
    "#{order.property_address}, #{order.property_city}, #{order.property_state} #{order.property_zip}"
  end
end
