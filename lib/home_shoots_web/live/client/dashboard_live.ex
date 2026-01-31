defmodule HomeShootsWeb.Client.DashboardLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.{Commerce, Accounts}

  @impl true
  def mount(_params, _session, socket) do
    scope = socket.assigns.current_scope
    client = get_client(scope)

    {:ok,
     socket
     |> assign(:page_title, "Dashboard")
     |> assign(:client, client)
     |> assign(:upcoming_bookings, load_upcoming_bookings(scope, client))
     |> assign(:past_bookings, load_past_bookings(scope, client))
     |> assign(:stats, calculate_stats(client))}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.client flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="space-y-8">
        <!-- Welcome Section -->
        <div class="relative overflow-hidden rounded-2xl bg-gradient-to-br from-blue-500 via-indigo-500 to-purple-600 p-8">
          <div class="absolute top-0 right-0 w-96 h-96 bg-white/10 rounded-full -translate-y-1/2 translate-x-1/3"></div>
          <div class="absolute bottom-0 left-0 w-64 h-64 bg-white/5 rounded-full translate-y-1/2 -translate-x-1/3"></div>

          <div class="relative flex flex-col md:flex-row md:items-center md:justify-between gap-6">
            <div>
              <p class="text-blue-200 text-sm font-medium uppercase tracking-wider">Welcome back</p>
              <h2 class="text-3xl font-bold text-white mt-1">Ready to capture your property?</h2>
              <p class="text-blue-100 mt-2 max-w-md">
                Professional real estate photography that helps your listings stand out and sell faster.
              </p>
            </div>

            <.link
              href={~p"/book"}
              class="inline-flex items-center gap-2 px-6 py-3 bg-white text-indigo-600 rounded-xl font-semibold hover:bg-blue-50 transition-all shadow-xl shadow-indigo-900/20 group"
            >
              <.icon name="hero-camera" class="size-5" />
              Book a New Shoot
              <.icon name="hero-arrow-right" class="size-4 group-hover:translate-x-1 transition-transform" />
            </.link>
          </div>
        </div>

        <!-- Stats Row -->
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <.stat_card
            icon="hero-camera"
            label="Total Shoots"
            value={@stats.total_bookings}
            color="blue"
          />
          <.stat_card
            icon="hero-calendar"
            label="Upcoming"
            value={@stats.upcoming_count}
            color="green"
          />
          <.stat_card
            icon="hero-photo"
            label="Photos Delivered"
            value={@stats.photos_delivered}
            color="purple"
          />
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Main Content -->
          <div class="lg:col-span-2 space-y-6">
            <!-- Upcoming Bookings -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50 flex items-center justify-between">
                <div class="flex items-center gap-3">
                  <div class="p-2 bg-blue-100 dark:bg-blue-900/30 rounded-lg">
                    <.icon name="hero-calendar-days" class="size-5 text-blue-600 dark:text-blue-400" />
                  </div>
                  <h3 class="font-semibold text-slate-800 dark:text-white">Upcoming Bookings</h3>
                </div>
                <.link href={~p"/dashboard/bookings"} class="text-sm text-blue-600 dark:text-blue-400 hover:text-blue-700 dark:hover:text-blue-300 font-medium">
                  View All
                </.link>
              </div>

              <div class="divide-y divide-slate-100 dark:divide-slate-700/50">
                <%= if Enum.empty?(@upcoming_bookings) do %>
                  <div class="px-6 py-12 text-center">
                    <div class="w-20 h-20 mx-auto bg-gradient-to-br from-blue-100 to-indigo-100 dark:from-blue-900/30 dark:to-indigo-900/30 rounded-2xl flex items-center justify-center mb-4">
                      <.icon name="hero-camera" class="size-10 text-blue-500 dark:text-blue-400" />
                    </div>
                    <h4 class="text-lg font-semibold text-slate-800 dark:text-white">No upcoming shoots</h4>
                    <p class="text-slate-500 dark:text-slate-400 mt-1">Book your first photography session today!</p>
                    <.link
                      href={~p"/book"}
                      class="inline-flex items-center gap-2 mt-4 px-4 py-2 bg-gradient-to-r from-blue-500 to-indigo-600 text-white rounded-lg font-medium hover:from-blue-600 hover:to-indigo-700 transition-all"
                    >
                      <.icon name="hero-plus" class="size-4" />
                      Book Now
                    </.link>
                  </div>
                <% else %>
                  <.upcoming_booking_card :for={booking <- Enum.take(@upcoming_bookings, 3)} booking={booking} />
                <% end %>
              </div>
            </div>

            <!-- Past Bookings -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50">
                <div class="flex items-center gap-3">
                  <div class="p-2 bg-slate-100 dark:bg-slate-700 rounded-lg">
                    <.icon name="hero-clock" class="size-5 text-slate-600 dark:text-slate-400" />
                  </div>
                  <h3 class="font-semibold text-slate-800 dark:text-white">Recent Shoots</h3>
                </div>
              </div>

              <div class="divide-y divide-slate-100 dark:divide-slate-700/50">
                <%= if Enum.empty?(@past_bookings) do %>
                  <div class="px-6 py-8 text-center">
                    <p class="text-slate-500 dark:text-slate-400">No past bookings yet</p>
                  </div>
                <% else %>
                  <.past_booking_row :for={booking <- Enum.take(@past_bookings, 5)} booking={booking} />
                <% end %>
              </div>
            </div>
          </div>

          <!-- Sidebar -->
          <div class="space-y-6">
            <!-- Account Status -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50">
                <div class="flex items-center gap-3">
                  <div class="p-2 bg-green-100 dark:bg-green-900/30 rounded-lg">
                    <.icon name="hero-check-badge" class="size-5 text-green-600 dark:text-green-400" />
                  </div>
                  <h3 class="font-semibold text-slate-800 dark:text-white">Account Status</h3>
                </div>
              </div>

              <div class="p-6">
                <div class="flex items-center gap-3 mb-4">
                  <div class="w-12 h-12 rounded-full bg-gradient-to-br from-blue-500 to-indigo-600 flex items-center justify-center">
                    <.icon name="hero-user" class="size-6 text-white" />
                  </div>
                  <div>
                    <p class="font-medium text-slate-800 dark:text-white">{@current_scope.user.email}</p>
                    <p class="text-sm text-slate-500 dark:text-slate-400">Active Member</p>
                  </div>
                </div>

                <div class="space-y-3">
                  <div class="flex items-center justify-between py-2 border-b border-slate-100 dark:border-slate-700">
                    <span class="text-sm text-slate-500 dark:text-slate-400">Member Since</span>
                    <span class="text-sm font-medium text-slate-700 dark:text-slate-200">{format_member_since(@current_scope.user)}</span>
                  </div>
                  <div class="flex items-center justify-between py-2">
                    <span class="text-sm text-slate-500 dark:text-slate-400">Account Type</span>
                    <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300">
                      Standard
                    </span>
                  </div>
                </div>
              </div>
            </div>

            <!-- Quick Links -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 p-6">
              <h3 class="font-semibold text-slate-800 dark:text-white mb-4">Quick Links</h3>
              <div class="space-y-2">
                <.link
                  href={~p"/book"}
                  class="flex items-center gap-3 p-3 rounded-xl bg-gradient-to-r from-blue-50 to-indigo-50 dark:from-blue-900/20 dark:to-indigo-900/20 hover:from-blue-100 hover:to-indigo-100 dark:hover:from-blue-900/30 dark:hover:to-indigo-900/30 transition-colors group"
                >
                  <div class="p-2 bg-blue-100 dark:bg-blue-900/30 rounded-lg group-hover:bg-blue-200 dark:group-hover:bg-blue-900/50 transition-colors">
                    <.icon name="hero-plus" class="size-4 text-blue-600 dark:text-blue-400" />
                  </div>
                  <span class="text-sm font-medium text-slate-700 dark:text-slate-200">Book New Shoot</span>
                </.link>

                <.link
                  href={~p"/dashboard/bookings"}
                  class="flex items-center gap-3 p-3 rounded-xl bg-slate-50 dark:bg-slate-700/50 hover:bg-slate-100 dark:hover:bg-slate-700 transition-colors group"
                >
                  <div class="p-2 bg-slate-200 dark:bg-slate-600 rounded-lg group-hover:bg-slate-300 dark:group-hover:bg-slate-500 transition-colors">
                    <.icon name="hero-folder" class="size-4 text-slate-600 dark:text-slate-300" />
                  </div>
                  <span class="text-sm font-medium text-slate-700 dark:text-slate-200">All Bookings</span>
                </.link>

                <.link
                  href={~p"/users/settings"}
                  class="flex items-center gap-3 p-3 rounded-xl bg-slate-50 dark:bg-slate-700/50 hover:bg-slate-100 dark:hover:bg-slate-700 transition-colors group"
                >
                  <div class="p-2 bg-slate-200 dark:bg-slate-600 rounded-lg group-hover:bg-slate-300 dark:group-hover:bg-slate-500 transition-colors">
                    <.icon name="hero-cog-6-tooth" class="size-4 text-slate-600 dark:text-slate-300" />
                  </div>
                  <span class="text-sm font-medium text-slate-700 dark:text-slate-200">Account Settings</span>
                </.link>
              </div>
            </div>

            <!-- Need Help? -->
            <div class="bg-gradient-to-br from-slate-50 to-slate-100 dark:from-slate-800 dark:to-slate-800/50 rounded-2xl border border-slate-200/50 dark:border-slate-700/50 p-6">
              <div class="flex items-start gap-3">
                <div class="p-2 bg-white dark:bg-slate-700 rounded-lg shadow-sm">
                  <.icon name="hero-question-mark-circle" class="size-5 text-slate-600 dark:text-slate-400" />
                </div>
                <div>
                  <h4 class="font-semibold text-slate-800 dark:text-white">Need Help?</h4>
                  <p class="text-sm text-slate-500 dark:text-slate-400 mt-1">
                    Our team is here to help with any questions about your booking.
                  </p>
                  <a href="mailto:support@homeshoots.com" class="inline-flex items-center gap-1 text-sm text-blue-600 dark:text-blue-400 hover:text-blue-700 dark:hover:text-blue-300 font-medium mt-2">
                    Contact Support
                    <.icon name="hero-arrow-right" class="size-3" />
                  </a>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </Layouts.client>
    """
  end

  # Components

  defp stat_card(assigns) do
    color_styles = %{
      "blue" => %{
        bg: "bg-blue-50 dark:bg-blue-900/20",
        icon_bg: "bg-blue-100 dark:bg-blue-900/30",
        icon: "text-blue-600 dark:text-blue-400"
      },
      "green" => %{
        bg: "bg-green-50 dark:bg-green-900/20",
        icon_bg: "bg-green-100 dark:bg-green-900/30",
        icon: "text-green-600 dark:text-green-400"
      },
      "purple" => %{
        bg: "bg-purple-50 dark:bg-purple-900/20",
        icon_bg: "bg-purple-100 dark:bg-purple-900/30",
        icon: "text-purple-600 dark:text-purple-400"
      }
    }

    styles = color_styles[assigns.color]
    assigns = assign(assigns, :styles, styles)

    ~H"""
    <div class={"rounded-2xl p-6 #{@styles.bg} border border-slate-200/50 dark:border-slate-700/50"}>
      <div class="flex items-center gap-4">
        <div class={"p-3 rounded-xl #{@styles.icon_bg}"}>
          <.icon name={@icon} class={"size-6 #{@styles.icon}"} />
        </div>
        <div>
          <p class="text-sm text-slate-500 dark:text-slate-400">{@label}</p>
          <p class="text-2xl font-bold text-slate-800 dark:text-white">{@value}</p>
        </div>
      </div>
    </div>
    """
  end

  defp upcoming_booking_card(assigns) do
    ~H"""
    <div class="px-6 py-5 hover:bg-slate-50 dark:hover:bg-slate-700/30 transition-colors">
      <div class="flex items-start gap-4">
        <!-- Date Badge -->
        <div class="flex-shrink-0 w-16 text-center">
          <div class="bg-gradient-to-br from-blue-500 to-indigo-600 rounded-xl p-3 shadow-lg shadow-blue-500/20">
            <div class="text-2xl font-bold text-white">{format_day(@booking.shoot)}</div>
            <div class="text-xs text-blue-100 uppercase">{format_month(@booking.shoot)}</div>
          </div>
        </div>

        <!-- Details -->
        <div class="flex-1 min-w-0">
          <div class="flex items-center gap-2 mb-1">
            <.order_status_badge status={@booking.status} />
          </div>
          <p class="font-medium text-slate-800 dark:text-white truncate">
            {short_address(@booking)}
          </p>
          <p class="text-sm text-slate-500 dark:text-slate-400 mt-1">
            {format_time(@booking.shoot)} &middot; {format_services(@booking)}
          </p>
        </div>

        <!-- Actions -->
        <div class="flex-shrink-0">
          <.link
            href={~p"/dashboard/bookings"}
            class="p-2 rounded-lg bg-slate-100 dark:bg-slate-700 text-slate-600 dark:text-slate-400 hover:bg-slate-200 dark:hover:bg-slate-600 transition-colors"
          >
            <.icon name="hero-chevron-right" class="size-5" />
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp past_booking_row(assigns) do
    ~H"""
    <div class="px-6 py-4 flex items-center justify-between hover:bg-slate-50 dark:hover:bg-slate-700/30 transition-colors">
      <div class="flex items-center gap-3 min-w-0">
        <div class="w-10 h-10 rounded-lg bg-slate-100 dark:bg-slate-700 flex items-center justify-center flex-shrink-0">
          <.icon name="hero-home" class="size-5 text-slate-500 dark:text-slate-400" />
        </div>
        <div class="min-w-0">
          <p class="text-sm font-medium text-slate-700 dark:text-slate-200 truncate">{short_address(@booking)}</p>
          <p class="text-xs text-slate-500 dark:text-slate-400">{format_full_date(@booking.shoot)}</p>
        </div>
      </div>

      <div class="flex items-center gap-3">
        <.order_status_badge status={@booking.status} />
        <%= if @booking.status == "completed" do %>
          <button class="p-2 rounded-lg bg-blue-100 dark:bg-blue-900/30 text-blue-600 dark:text-blue-400 hover:bg-blue-200 dark:hover:bg-blue-900/50 transition-colors" title="View Photos">
            <.icon name="hero-photo" class="size-4" />
          </button>
        <% end %>
      </div>
    </div>
    """
  end

  defp order_status_badge(assigns) do
    {bg_class, text_class, label} = order_status_styles(assigns.status)
    assigns = assigns |> assign(:bg_class, bg_class) |> assign(:text_class, text_class) |> assign(:label, label)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@bg_class} #{@text_class}"}>
      {@label}
    </span>
    """
  end

  defp order_status_styles("draft"), do: {"bg-slate-100 dark:bg-slate-700", "text-slate-600 dark:text-slate-300", "Draft"}
  defp order_status_styles("pending"), do: {"bg-amber-100 dark:bg-amber-900/30", "text-amber-700 dark:text-amber-300", "Pending"}
  defp order_status_styles("confirmed"), do: {"bg-blue-100 dark:bg-blue-900/30", "text-blue-700 dark:text-blue-300", "Confirmed"}
  defp order_status_styles("completed"), do: {"bg-green-100 dark:bg-green-900/30", "text-green-700 dark:text-green-300", "Completed"}
  defp order_status_styles("cancelled"), do: {"bg-red-100 dark:bg-red-900/30", "text-red-700 dark:text-red-300", "Cancelled"}
  defp order_status_styles(_), do: {"bg-slate-100 dark:bg-slate-700", "text-slate-600 dark:text-slate-300", "Unknown"}

  # Private Functions

  defp get_client(%{user: user} = scope) do
    Accounts.get_client_by_user(scope, user.id)
  rescue
    _ -> nil
  end

  defp load_upcoming_bookings(_scope, nil), do: []
  defp load_upcoming_bookings(scope, client) do
    Commerce.list_upcoming_orders_for_client(scope, client.id)
  rescue
    _ -> []
  end

  defp load_past_bookings(_scope, nil), do: []
  defp load_past_bookings(scope, client) do
    Commerce.list_past_orders_for_client(scope, client.id)
  rescue
    _ -> []
  end

  defp calculate_stats(nil), do: %{total_bookings: 0, upcoming_count: 0, photos_delivered: 0}
  defp calculate_stats(_client) do
    # Placeholder stats
    %{
      total_bookings: 0,
      upcoming_count: 0,
      photos_delivered: 0
    }
  end

  defp format_day(%{scheduled_date: date}) when not is_nil(date), do: date.day
  defp format_day(_), do: "--"

  defp format_month(%{scheduled_date: date}) when not is_nil(date) do
    Calendar.strftime(date, "%b")
  end
  defp format_month(_), do: ""

  defp format_time(%{scheduled_time: time}) when not is_nil(time) do
    Calendar.strftime(time, "%I:%M %p")
  end
  defp format_time(_), do: "TBD"

  defp format_full_date(%{scheduled_date: date}) when not is_nil(date) do
    Calendar.strftime(date, "%B %d, %Y")
  end
  defp format_full_date(_), do: "Date TBD"

  defp format_services(_booking) do
    # Would pull from order_items
    "Photography"
  end

  defp short_address(%{property_address: addr}) when not is_nil(addr) and addr != "" do
    addr
  end
  defp short_address(_), do: "Address TBD"

  defp format_member_since(%{inserted_at: date}) when not is_nil(date) do
    Calendar.strftime(date, "%b %Y")
  end
  defp format_member_since(_), do: "Recently"
end
