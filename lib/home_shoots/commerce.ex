defmodule HomeShoots.Commerce do
  @moduledoc """
  The Commerce context.
  Manages orders and order items.
  All operations are scoped to a company for multi-tenancy.
  """

  import Ecto.Query, warn: false
  alias HomeShoots.Repo

  alias HomeShoots.Accounts.Scope
  alias HomeShoots.Commerce.{Order, OrderItem, QuestionResponse}

  # Orders

  def list_orders(%Scope{} = scope, opts \\ []) do
    Order
    |> where([o], o.company_id == ^Scope.company_id!(scope))
    |> filter_orders(opts)
    |> order_by([o], desc: o.inserted_at)
    |> preload([:client, :territory, :order_items])
    |> Repo.all()
  end

  defp filter_orders(query, opts) do
    Enum.reduce(opts, query, fn
      {:status, status}, q -> where(q, [o], o.status == ^status)
      {:client_id, id}, q -> where(q, [o], o.client_id == ^id)
      {:territory_id, id}, q -> where(q, [o], o.territory_id == ^id)
      {:date_range, {from, to}}, q -> where(q, [o], o.inserted_at >= ^from and o.inserted_at <= ^to)
      {:limit, limit}, q -> limit(q, ^limit)
      _, q -> q
    end)
  end

  def get_order!(%Scope{} = scope, id) do
    Order
    |> where([o], o.company_id == ^Scope.company_id!(scope) and o.id == ^id)
    |> Repo.one!()
    |> Repo.preload([:client, :territory, :order_items, :shoot])
  end

  def get_order(%Scope{} = scope, id) do
    Order
    |> where([o], o.company_id == ^Scope.company_id!(scope) and o.id == ^id)
    |> Repo.one()
    |> case do
      nil -> nil
      order -> Repo.preload(order, [:client, :territory, :order_items, :shoot])
    end
  end

  def get_order_by_number(%Scope{} = scope, order_number) do
    Order
    |> where([o], o.company_id == ^Scope.company_id!(scope) and o.order_number == ^order_number)
    |> Repo.one()
  end

  def create_order(%Scope{} = scope, attrs \\ %{}) do
    company_id = Scope.company_id!(scope)

    attrs =
      attrs
      |> Map.put(:company_id, company_id)
      |> Map.put_new(:order_number, Order.generate_order_number())

    %Order{}
    |> Order.changeset(attrs)
    |> Repo.insert()
  end

  def update_order(%Order{} = order, attrs) do
    order
    |> Order.changeset(attrs)
    |> Repo.update()
  end

  def delete_order(%Order{} = order) do
    Repo.delete(order)
  end

  def change_order(%Order{} = order, attrs \\ %{}) do
    Order.changeset(order, attrs)
  end

  # Order Items

  def add_order_item(%Scope{} = scope, %Order{} = order, attrs) do
    attrs =
      attrs
      |> Map.put(:order_id, order.id)
      |> Map.put(:company_id, Scope.company_id!(scope))

    %OrderItem{}
    |> OrderItem.changeset(attrs)
    |> Repo.insert()
  end

  def remove_order_item(%OrderItem{} = item) do
    Repo.delete(item)
  end

  def get_order_item!(%Scope{} = scope, id) do
    OrderItem
    |> where([i], i.company_id == ^Scope.company_id!(scope) and i.id == ^id)
    |> Repo.one!()
  end

  # Question Responses

  def save_question_response(%Scope{} = scope, attrs) do
    attrs = Map.put(attrs, :company_id, Scope.company_id!(scope))

    %QuestionResponse{}
    |> QuestionResponse.changeset(attrs)
    |> Repo.insert(
      on_conflict: {:replace, [:response_value, :response_options, :file_urls, :updated_at]},
      conflict_target: [:order_id, :question_id]
    )
  end

  def get_question_responses(%Scope{} = scope, order_id) do
    QuestionResponse
    |> where([r], r.company_id == ^Scope.company_id!(scope))
    |> where([r], r.order_id == ^order_id)
    |> preload(:question)
    |> Repo.all()
  end

  # Order Calculations

  def recalculate_order_totals(%Order{} = order) do
    items = Repo.all(from i in OrderItem, where: i.order_id == ^order.id)

    subtotal = Enum.reduce(items, Decimal.new(0), fn item, acc ->
      Decimal.add(acc, item.line_total)
    end)

    total = Decimal.add(subtotal, order.adjustments_total)

    update_order(order, %{subtotal: subtotal, total_amount: total})
  end

  # Client Order Queries

  @doc """
  List orders for a client with optional filter.
  """
  def list_orders_for_client(%Scope{} = scope, client_id, filter \\ "all") do
    base_query =
      Order
      |> where([o], o.company_id == ^Scope.company_id!(scope))
      |> where([o], o.client_id == ^client_id)
      |> preload([:territory, :order_items, :shoot])
      |> order_by([o], desc: o.inserted_at)

    case filter do
      "upcoming" ->
        today = Date.utc_today()
        from(o in base_query,
          left_join: s in assoc(o, :shoot),
          where: o.status in ["pending", "confirmed"] and
                 (is_nil(s.scheduled_date) or s.scheduled_date >= ^today)
        )
        |> Repo.all()

      "pending" ->
        base_query |> where([o], o.status == "pending") |> Repo.all()

      "completed" ->
        base_query |> where([o], o.status == "completed") |> Repo.all()

      "cancelled" ->
        base_query |> where([o], o.status == "cancelled") |> Repo.all()

      _ ->
        Repo.all(base_query)
    end
  end

  @doc """
  List upcoming orders for a client.
  """
  def list_upcoming_orders_for_client(%Scope{} = scope, client_id) do
    today = Date.utc_today()

    Order
    |> where([o], o.company_id == ^Scope.company_id!(scope))
    |> where([o], o.client_id == ^client_id)
    |> where([o], o.status in ["pending", "confirmed"])
    |> join(:left, [o], s in assoc(o, :shoot))
    |> where([o, s], is_nil(s.scheduled_date) or s.scheduled_date >= ^today)
    |> order_by([o, s], asc: s.scheduled_date)
    |> preload([:territory, :order_items, :shoot])
    |> Repo.all()
  end

  @doc """
  List past orders for a client.
  """
  def list_past_orders_for_client(%Scope{} = scope, client_id) do
    today = Date.utc_today()

    Order
    |> where([o], o.company_id == ^Scope.company_id!(scope))
    |> where([o], o.client_id == ^client_id)
    |> join(:left, [o], s in assoc(o, :shoot))
    |> where([o, s], o.status == "completed" or (not is_nil(s.scheduled_date) and s.scheduled_date < ^today))
    |> order_by([o, s], desc: s.scheduled_date)
    |> preload([:territory, :order_items, :shoot])
    |> limit(10)
    |> Repo.all()
  end

  @doc """
  Cancel an order.
  """
  def cancel_order(%Scope{} = scope, order_id) do
    order = get_order!(scope, order_id)
    update_order(order, %{status: "cancelled"})
  end
end
