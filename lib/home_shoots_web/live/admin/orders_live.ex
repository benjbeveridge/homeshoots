defmodule HomeShootsWeb.Admin.OrdersLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.Commerce

  @impl true
  def mount(_params, _session, socket) do
    {:ok, load_data(socket)}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Orders")
    |> assign(:order, nil)
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Order")
    |> assign(:order, nil)
  end

  defp apply_action(socket, :show, %{"id" => id}) do
    scope = socket.assigns.current_scope
    order = Commerce.get_order!(scope, id)

    socket
    |> assign(:page_title, "Order Details")
    |> assign(:order, order)
  end

  defp load_data(socket) do
    scope = socket.assigns.current_scope
    orders = Commerce.list_orders(scope, limit: 50)

    socket
    |> assign(:page_title, "Orders")
    |> assign(:orders, orders)
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    scope = socket.assigns.current_scope
    order = Commerce.get_order!(scope, id)

    case Commerce.delete_order(order) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Order deleted successfully")
         |> load_data()}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to delete order")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.admin flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="space-y-4">
        <div class="flex justify-between items-center">
          <h2 class="text-lg font-semibold">All Orders</h2>
          <.link navigate={~p"/admin/orders/new"} class="btn btn-primary btn-sm">
            <.icon name="hero-plus" class="size-4" /> New Order
          </.link>
        </div>

        <div class="card bg-base-100 shadow overflow-hidden">
          <div class="overflow-x-auto">
            <table class="table">
              <thead>
                <tr>
                  <th>Order #</th>
                  <th>Client</th>
                  <th>Territory</th>
                  <th>Status</th>
                  <th>Scheduled</th>
                  <th>Total</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                <%= if Enum.empty?(@orders) do %>
                  <tr>
                    <td colspan="7" class="text-center py-8 text-base-content/60">
                      No orders yet. Create your first order to get started.
                    </td>
                  </tr>
                <% else %>
                  <%= for order <- @orders do %>
                    <tr>
                      <td class="font-mono text-sm">{order.order_number || String.slice(order.id, 0, 8)}</td>
                      <td>{get_client_name(order)}</td>
                      <td>{order.territory && order.territory.name || "-"}</td>
                      <td><.order_status status={order.status} /></td>
                      <td>{format_date(order.scheduled_date)}</td>
                      <td class="font-semibold">${Decimal.to_string(order.total_amount || Decimal.new(0))}</td>
                      <td class="space-x-1">
                        <.link navigate={~p"/admin/orders/#{order.id}"} class="btn btn-ghost btn-xs">View</.link>
                      </td>
                    </tr>
                  <% end %>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>

      <.modal :if={@live_action == :show && @order} id="order-modal" show on_cancel={JS.patch(~p"/admin/orders")}>
        <.order_detail order={@order} />
      </.modal>

      <.modal :if={@live_action == :new} id="new-order-modal" show on_cancel={JS.patch(~p"/admin/orders")}>
        <h3 class="text-lg font-bold mb-4">New Order</h3>
        <div class="alert alert-info">
          <.icon name="hero-information-circle" class="size-5" />
          <span>For full order creation, use the booking flow at <.link navigate={~p"/book"} class="link">Book a Shoot</.link></span>
        </div>
        <div class="modal-action">
          <.link navigate={~p"/admin/orders"} class="btn">Close</.link>
        </div>
      </.modal>
    </Layouts.admin>
    """
  end

  defp order_detail(assigns) do
    ~H"""
    <h3 class="text-lg font-bold mb-4">Order Details</h3>

    <div class="space-y-4">
      <div class="grid grid-cols-2 gap-4">
        <div>
          <label class="text-sm text-base-content/60">Order Number</label>
          <div class="font-mono">{@order.order_number || String.slice(@order.id, 0, 8)}</div>
        </div>
        <div>
          <label class="text-sm text-base-content/60">Status</label>
          <div><.order_status status={@order.status} /></div>
        </div>
      </div>

      <div class="grid grid-cols-2 gap-4">
        <div>
          <label class="text-sm text-base-content/60">Client</label>
          <div>{get_client_name(@order)}</div>
        </div>
        <div>
          <label class="text-sm text-base-content/60">Territory</label>
          <div>{@order.territory && @order.territory.name || "-"}</div>
        </div>
      </div>

      <div class="grid grid-cols-2 gap-4">
        <div>
          <label class="text-sm text-base-content/60">Scheduled Date</label>
          <div>{format_date(@order.scheduled_date)}</div>
        </div>
        <div>
          <label class="text-sm text-base-content/60">Scheduled Time</label>
          <div>{format_time(@order.scheduled_time)}</div>
        </div>
      </div>

      <div>
        <label class="text-sm text-base-content/60">Property Address</label>
        <div>{@order.property_address || "-"}</div>
      </div>

      <%= if @order.special_instructions do %>
        <div>
          <label class="text-sm text-base-content/60">Special Instructions</label>
          <div class="text-sm">{@order.special_instructions}</div>
        </div>
      <% end %>

      <div class="divider">Order Items</div>

      <%= if Enum.empty?(@order.order_items || []) do %>
        <div class="text-center text-base-content/60 py-4">No items</div>
      <% else %>
        <div class="space-y-2">
          <%= for item <- @order.order_items do %>
            <div class="flex justify-between items-center p-2 bg-base-200 rounded">
              <span>{item.product_name || "Item"}</span>
              <span class="font-semibold">${Decimal.to_string(item.unit_price || Decimal.new(0))}</span>
            </div>
          <% end %>
        </div>
      <% end %>

      <div class="divider"></div>

      <div class="flex justify-between items-center text-lg font-bold">
        <span>Total</span>
        <span>${Decimal.to_string(@order.total_amount || Decimal.new(0))}</span>
      </div>
    </div>

    <div class="modal-action">
      <.link navigate={~p"/admin/orders"} class="btn">Close</.link>
    </div>
    """
  end

  defp order_status(assigns) do
    status_classes = %{
      "pending" => "badge-warning",
      "confirmed" => "badge-info",
      "scheduled" => "badge-primary",
      "in_progress" => "badge-accent",
      "completed" => "badge-success",
      "cancelled" => "badge-error"
    }

    assigns = assign(assigns, :class, status_classes[assigns.status] || "badge-ghost")

    ~H"""
    <span class={"badge badge-sm #{@class}"}>{@status}</span>
    """
  end

  defp get_client_name(%{client: %{user: user}}) when not is_nil(user) do
    "#{user.first_name} #{user.last_name}"
  end
  defp get_client_name(%{guest_email: email}) when is_binary(email) and email != "" do
    email
  end
  defp get_client_name(_), do: "Guest"

  defp format_date(nil), do: "-"
  defp format_date(date) do
    Calendar.strftime(date, "%b %d, %Y")
  end

  defp format_time(nil), do: "-"
  defp format_time(time) do
    Calendar.strftime(time, "%I:%M %p")
  end
end
