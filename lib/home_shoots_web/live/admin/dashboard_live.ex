defmodule HomeShootsWeb.Admin.DashboardLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.{Commerce, Scheduling, Accounts, Catalog}

  @impl true
  def mount(_params, _session, socket) do
    scope = socket.assigns.current_scope
    stats = load_stats(scope)

    {:ok,
     socket
     |> assign(:page_title, "Dashboard")
     |> assign(:stats, stats)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.admin flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="space-y-6">
        <!-- Stats Cards -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          <.stat_card
            title="Total Orders"
            value={@stats.orders_count}
            icon="hero-clipboard-document-list"
            color="primary"
          />
          <.stat_card
            title="Active Photographers"
            value={@stats.photographers_count}
            icon="hero-users"
            color="success"
          />
          <.stat_card
            title="Territories"
            value={@stats.territories_count}
            icon="hero-map"
            color="info"
          />
          <.stat_card
            title="Products"
            value={@stats.products_count}
            icon="hero-shopping-bag"
            color="warning"
          />
        </div>

        <!-- Quick Actions -->
        <div class="card bg-base-100 shadow">
          <div class="card-body">
            <h2 class="card-title">Quick Actions</h2>
            <div class="flex flex-wrap gap-2">
              <.link href={~p"/admin/orders"} class="btn btn-primary btn-sm">
                <.icon name="hero-plus" class="size-4" /> New Order
              </.link>
              <.link href={~p"/admin/photographers"} class="btn btn-outline btn-sm">
                <.icon name="hero-user-plus" class="size-4" /> Add Photographer
              </.link>
              <.link href={~p"/admin/products"} class="btn btn-outline btn-sm">
                <.icon name="hero-plus" class="size-4" /> Add Product
              </.link>
            </div>
          </div>
        </div>

        <!-- Recent Activity placeholder -->
        <div class="card bg-base-100 shadow">
          <div class="card-body">
            <h2 class="card-title">Recent Activity</h2>
            <p class="text-base-content/60">Activity feed coming soon...</p>
          </div>
        </div>
      </div>
    </Layouts.admin>
    """
  end

  defp stat_card(assigns) do
    color_classes = %{
      "primary" => "text-primary",
      "success" => "text-success",
      "info" => "text-info",
      "warning" => "text-warning"
    }

    assigns = assign(assigns, :color_class, color_classes[assigns.color] || "text-primary")

    ~H"""
    <div class="card bg-base-100 shadow">
      <div class="card-body">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-sm text-base-content/60">{@title}</p>
            <p class="text-3xl font-bold">{@value}</p>
          </div>
          <div class={"p-3 rounded-full bg-base-200 #{@color_class}"}>
            <.icon name={@icon} class="size-6" />
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp load_stats(scope) do
    %{
      orders_count: length(Commerce.list_orders(scope, limit: 1000)),
      photographers_count: length(Accounts.list_photographers(scope)),
      territories_count: length(Scheduling.list_territories(scope)),
      products_count: length(Catalog.list_products(scope))
    }
  end
end
