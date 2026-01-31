defmodule HomeShoots.Commerce.OrderItem do
  @moduledoc """
  Line items within an order.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "order_items" do
    belongs_to :company, Company
    belongs_to :order, HomeShoots.Commerce.Order
    belongs_to :product, HomeShoots.Catalog.Product
    belongs_to :add_on, HomeShoots.Catalog.AddOn
    field :name, :string
    field :quantity, :integer, default: 1
    field :unit_price, :decimal
    field :line_total, :decimal
    field :duration_minutes, :integer, default: 0
    field :sort_order, :integer, default: 0

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id order_id name unit_price line_total)a
  @optional_fields ~w(product_id add_on_id quantity duration_minutes sort_order)a

  @doc false
  def changeset(item, attrs) do
    item
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:quantity, greater_than: 0)
    |> validate_has_item()
    |> calculate_line_total()
  end

  defp validate_has_item(changeset) do
    product_id = get_field(changeset, :product_id)
    add_on_id = get_field(changeset, :add_on_id)

    if is_nil(product_id) and is_nil(add_on_id) do
      add_error(changeset, :product_id, "must have either a product or add-on")
    else
      changeset
    end
  end

  defp calculate_line_total(changeset) do
    quantity = get_field(changeset, :quantity) || 1
    unit_price = get_field(changeset, :unit_price)

    if unit_price do
      line_total = Decimal.mult(unit_price, quantity)
      put_change(changeset, :line_total, line_total)
    else
      changeset
    end
  end
end
