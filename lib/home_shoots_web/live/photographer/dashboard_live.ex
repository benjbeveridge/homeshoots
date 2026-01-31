defmodule HomeShootsWeb.Photographer.DashboardLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.{Scheduling, Accounts}

  @impl true
  def mount(_params, _session, socket) do
    scope = socket.assigns.current_scope
    photographer = get_photographer(scope)
    today = Date.utc_today()

    {:ok,
     socket
     |> assign(:page_title, "Dashboard")
     |> assign(:photographer, photographer)
     |> assign(:today, today)
     |> assign(:selected_date, today)
     |> assign(:today_shoots, load_today_shoots(scope, photographer, today))
     |> assign(:week_shoots, load_week_shoots(scope, photographer, today))
     |> assign(:recent_shoots, load_recent_shoots(scope, photographer))
     |> assign(:earnings, calculate_earnings(photographer))
     |> assign(:territories, load_territories(photographer))}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.photographer flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="space-y-8">
        <!-- Welcome Banner -->
        <div class="relative overflow-hidden rounded-2xl bg-gradient-to-br from-amber-400 via-orange-400 to-rose-400 p-8">
          <div class="absolute top-0 right-0 w-64 h-64 bg-white/10 rounded-full -translate-y-1/2 translate-x-1/2"></div>
          <div class="absolute bottom-0 left-0 w-48 h-48 bg-white/10 rounded-full translate-y-1/2 -translate-x-1/2"></div>
          <div class="relative">
            <p class="text-amber-900/60 text-sm font-medium uppercase tracking-wider">{format_date(@today)}</p>
            <h2 class="text-3xl font-bold text-white mt-1">Welcome back!</h2>
            <p class="text-white/80 mt-2">
              <%= if length(@today_shoots) > 0 do %>
                You have <span class="font-bold text-white"><%= length(@today_shoots) %> shoot<%= if length(@today_shoots) != 1, do: "s" %></span> scheduled for today.
              <% else %>
                No shoots scheduled for today. Enjoy your day off!
              <% end %>
            </p>
          </div>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Main Content -->
          <div class="lg:col-span-2 space-y-6">
            <!-- Today's Schedule -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50 flex items-center justify-between">
                <div class="flex items-center gap-3">
                  <div class="p-2 bg-amber-100 dark:bg-amber-900/30 rounded-lg">
                    <.icon name="hero-calendar-days" class="size-5 text-amber-600 dark:text-amber-400" />
                  </div>
                  <h3 class="font-semibold text-slate-800 dark:text-white">Today's Schedule</h3>
                </div>
                <.link href={~p"/photographer/schedule"} class="text-sm text-amber-600 dark:text-amber-400 hover:text-amber-700 dark:hover:text-amber-300 font-medium">
                  View Full Calendar
                </.link>
              </div>

              <div class="divide-y divide-slate-100 dark:divide-slate-700/50">
                <%= if Enum.empty?(@today_shoots) do %>
                  <div class="px-6 py-12 text-center">
                    <div class="w-16 h-16 mx-auto bg-slate-100 dark:bg-slate-700 rounded-full flex items-center justify-center mb-4">
                      <.icon name="hero-sun" class="size-8 text-slate-400" />
                    </div>
                    <p class="text-slate-500 dark:text-slate-400">No shoots scheduled for today</p>
                  </div>
                <% else %>
                  <.shoot_card :for={shoot <- @today_shoots} shoot={shoot} />
                <% end %>
              </div>
            </div>

            <!-- Weekly Overview -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50">
                <div class="flex items-center gap-3">
                  <div class="p-2 bg-blue-100 dark:bg-blue-900/30 rounded-lg">
                    <.icon name="hero-calendar" class="size-5 text-blue-600 dark:text-blue-400" />
                  </div>
                  <h3 class="font-semibold text-slate-800 dark:text-white">This Week</h3>
                </div>
              </div>

              <div class="p-6">
                <.week_calendar today={@today} shoots={@week_shoots} />
              </div>
            </div>

            <!-- Recent Shoots -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50">
                <div class="flex items-center gap-3">
                  <div class="p-2 bg-green-100 dark:bg-green-900/30 rounded-lg">
                    <.icon name="hero-clock" class="size-5 text-green-600 dark:text-green-400" />
                  </div>
                  <h3 class="font-semibold text-slate-800 dark:text-white">Recent Shoots</h3>
                </div>
              </div>

              <div class="divide-y divide-slate-100 dark:divide-slate-700/50">
                <%= if Enum.empty?(@recent_shoots) do %>
                  <div class="px-6 py-8 text-center">
                    <p class="text-slate-500 dark:text-slate-400">No recent shoots</p>
                  </div>
                <% else %>
                  <.recent_shoot_row :for={shoot <- Enum.take(@recent_shoots, 5)} shoot={shoot} />
                <% end %>
              </div>
            </div>
          </div>

          <!-- Sidebar -->
          <div class="space-y-6">
            <!-- Earnings Card -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50">
                <div class="flex items-center gap-3">
                  <div class="p-2 bg-emerald-100 dark:bg-emerald-900/30 rounded-lg">
                    <.icon name="hero-currency-dollar" class="size-5 text-emerald-600 dark:text-emerald-400" />
                  </div>
                  <h3 class="font-semibold text-slate-800 dark:text-white">Earnings</h3>
                </div>
              </div>

              <div class="p-6 space-y-6">
                <div>
                  <p class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-medium">This Week</p>
                  <p class="text-3xl font-bold text-slate-800 dark:text-white mt-1">{format_currency(@earnings.this_week)}</p>
                  <p class="text-sm text-slate-500 dark:text-slate-400 mt-1">{@earnings.week_shoots} shoots</p>
                </div>

                <div class="h-px bg-slate-200 dark:bg-slate-700"></div>

                <div>
                  <p class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-medium">This Month</p>
                  <p class="text-2xl font-bold text-slate-800 dark:text-white mt-1">{format_currency(@earnings.this_month)}</p>
                  <p class="text-sm text-slate-500 dark:text-slate-400 mt-1">{@earnings.month_shoots} shoots</p>
                </div>
              </div>
            </div>

            <!-- Territories -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50">
                <div class="flex items-center gap-3">
                  <div class="p-2 bg-purple-100 dark:bg-purple-900/30 rounded-lg">
                    <.icon name="hero-map-pin" class="size-5 text-purple-600 dark:text-purple-400" />
                  </div>
                  <h3 class="font-semibold text-slate-800 dark:text-white">Your Territories</h3>
                </div>
              </div>

              <div class="p-4">
                <%= if Enum.empty?(@territories) do %>
                  <p class="text-center text-slate-500 dark:text-slate-400 py-4">No territories assigned</p>
                <% else %>
                  <div class="space-y-2">
                    <div :for={territory <- @territories} class="flex items-center gap-3 p-3 rounded-xl bg-slate-50 dark:bg-slate-700/50">
                      <div class="w-3 h-3 rounded-full bg-gradient-to-r from-purple-400 to-pink-400"></div>
                      <span class="text-sm font-medium text-slate-700 dark:text-slate-200">{territory.name}</span>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>

            <!-- Quick Actions -->
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 p-6">
              <h3 class="font-semibold text-slate-800 dark:text-white mb-4">Quick Actions</h3>
              <div class="space-y-3">
                <.link href={~p"/photographer/schedule"} class="flex items-center gap-3 p-3 rounded-xl bg-slate-50 dark:bg-slate-700/50 hover:bg-slate-100 dark:hover:bg-slate-700 transition-colors group">
                  <div class="p-2 bg-amber-100 dark:bg-amber-900/30 rounded-lg group-hover:bg-amber-200 dark:group-hover:bg-amber-900/50 transition-colors">
                    <.icon name="hero-calendar" class="size-4 text-amber-600 dark:text-amber-400" />
                  </div>
                  <span class="text-sm font-medium text-slate-700 dark:text-slate-200">View Full Schedule</span>
                </.link>

                <.link href={~p"/users/settings"} class="flex items-center gap-3 p-3 rounded-xl bg-slate-50 dark:bg-slate-700/50 hover:bg-slate-100 dark:hover:bg-slate-700 transition-colors group">
                  <div class="p-2 bg-slate-200 dark:bg-slate-600 rounded-lg group-hover:bg-slate-300 dark:group-hover:bg-slate-500 transition-colors">
                    <.icon name="hero-cog-6-tooth" class="size-4 text-slate-600 dark:text-slate-300" />
                  </div>
                  <span class="text-sm font-medium text-slate-700 dark:text-slate-200">Settings</span>
                </.link>
              </div>
            </div>
          </div>
        </div>
      </div>
    </Layouts.photographer>
    """
  end

  # Components

  defp shoot_card(assigns) do
    ~H"""
    <div class="px-6 py-4 hover:bg-slate-50 dark:hover:bg-slate-700/30 transition-colors">
      <div class="flex items-start gap-4">
        <div class="flex-shrink-0 text-center">
          <div class="text-2xl font-bold text-slate-800 dark:text-white">{format_time(@shoot.scheduled_time)}</div>
          <div class="text-xs text-slate-500 dark:text-slate-400 uppercase">{format_time_period(@shoot.scheduled_time)}</div>
        </div>

        <div class="flex-1 min-w-0">
          <div class="flex items-center gap-2 mb-1">
            <.status_badge status={@shoot.status} />
            <%= if @shoot.is_twilight do %>
              <span class="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium bg-purple-100 dark:bg-purple-900/30 text-purple-700 dark:text-purple-300">
                <.icon name="hero-moon" class="size-3" /> Twilight
              </span>
            <% end %>
          </div>
          <p class="text-sm font-medium text-slate-700 dark:text-slate-200 truncate">{@shoot.address}</p>
          <p class="text-sm text-slate-500 dark:text-slate-400 mt-1">{@shoot.duration_minutes} min</p>
        </div>

        <div class="flex-shrink-0 flex gap-2">
          <button
            phx-click="start_shoot"
            phx-value-id={@shoot.id}
            class="p-2 rounded-lg bg-amber-100 dark:bg-amber-900/30 text-amber-600 dark:text-amber-400 hover:bg-amber-200 dark:hover:bg-amber-900/50 transition-colors"
            title="Start Shoot"
          >
            <.icon name="hero-play" class="size-4" />
          </button>
          <button class="p-2 rounded-lg bg-slate-100 dark:bg-slate-700 text-slate-600 dark:text-slate-400 hover:bg-slate-200 dark:hover:bg-slate-600 transition-colors" title="View Details">
            <.icon name="hero-chevron-right" class="size-4" />
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp week_calendar(assigns) do
    week_start = Date.beginning_of_week(assigns.today, :monday)
    week_days = Enum.map(0..6, fn i -> Date.add(week_start, i) end)
    assigns = assign(assigns, :week_days, week_days)

    ~H"""
    <div class="grid grid-cols-7 gap-2">
      <div :for={day <- @week_days} class="text-center">
        <div class="text-xs font-medium text-slate-500 dark:text-slate-400 uppercase mb-2">
          {Calendar.strftime(day, "%a")}
        </div>
        <div class={[
          "w-10 h-10 mx-auto rounded-xl flex items-center justify-center text-sm font-medium transition-all",
          day == @today && "bg-gradient-to-br from-amber-400 to-orange-500 text-white shadow-lg shadow-amber-400/30",
          day != @today && has_shoots?(day, @shoots) && "bg-amber-100 dark:bg-amber-900/30 text-amber-700 dark:text-amber-300",
          day != @today && !has_shoots?(day, @shoots) && "text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-700"
        ]}>
          {day.day}
        </div>
        <div :if={has_shoots?(day, @shoots)} class="mt-1">
          <div class="w-1.5 h-1.5 mx-auto rounded-full bg-amber-400"></div>
        </div>
      </div>
    </div>
    """
  end

  defp recent_shoot_row(assigns) do
    ~H"""
    <div class="px-6 py-3 flex items-center justify-between hover:bg-slate-50 dark:hover:bg-slate-700/30 transition-colors">
      <div class="flex items-center gap-3 min-w-0">
        <div class="w-10 h-10 rounded-lg bg-slate-100 dark:bg-slate-700 flex items-center justify-center flex-shrink-0">
          <.icon name="hero-home" class="size-5 text-slate-500 dark:text-slate-400" />
        </div>
        <div class="min-w-0">
          <p class="text-sm font-medium text-slate-700 dark:text-slate-200 truncate">{truncate_address(@shoot.address)}</p>
          <p class="text-xs text-slate-500 dark:text-slate-400">{format_date(@shoot.scheduled_date)}</p>
        </div>
      </div>
      <.status_badge status={@shoot.status} />
    </div>
    """
  end

  defp status_badge(assigns) do
    {bg_class, text_class, label} = status_styles(assigns.status)
    assigns = assigns |> assign(:bg_class, bg_class) |> assign(:text_class, text_class) |> assign(:label, label)

    ~H"""
    <span class={"inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium #{@bg_class} #{@text_class}"}>
      {@label}
    </span>
    """
  end

  defp status_styles("scheduled"), do: {"bg-blue-100 dark:bg-blue-900/30", "text-blue-700 dark:text-blue-300", "Scheduled"}
  defp status_styles("confirmed"), do: {"bg-green-100 dark:bg-green-900/30", "text-green-700 dark:text-green-300", "Confirmed"}
  defp status_styles("in_progress"), do: {"bg-amber-100 dark:bg-amber-900/30", "text-amber-700 dark:text-amber-300", "In Progress"}
  defp status_styles("completed"), do: {"bg-slate-100 dark:bg-slate-700", "text-slate-600 dark:text-slate-300", "Completed"}
  defp status_styles("cancelled"), do: {"bg-red-100 dark:bg-red-900/30", "text-red-700 dark:text-red-300", "Cancelled"}
  defp status_styles(_), do: {"bg-slate-100 dark:bg-slate-700", "text-slate-600 dark:text-slate-300", "Unknown"}

  # Event Handlers

  @impl true
  def handle_event("start_shoot", %{"id" => shoot_id}, socket) do
    scope = socket.assigns.current_scope
    case Scheduling.update_shoot_status(scope, shoot_id, "in_progress") do
      {:ok, _shoot} ->
        {:noreply,
         socket
         |> put_flash(:info, "Shoot started!")
         |> assign(:today_shoots, load_today_shoots(scope, socket.assigns.photographer, socket.assigns.today))}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not start shoot")}
    end
  end

  # Private Functions

  defp get_photographer(%{user: user} = scope) do
    Accounts.get_photographer_by_user(scope, user.id)
  rescue
    _ -> nil
  end

  defp load_today_shoots(_scope, nil, _today), do: []
  defp load_today_shoots(scope, photographer, today) do
    Scheduling.list_shoots_for_photographer(scope, photographer.id, today)
  rescue
    _ -> []
  end

  defp load_week_shoots(_scope, nil, _today), do: []
  defp load_week_shoots(scope, photographer, today) do
    week_start = Date.beginning_of_week(today, :monday)
    week_end = Date.add(week_start, 6)
    Scheduling.list_shoots_for_photographer_range(scope, photographer.id, week_start, week_end)
  rescue
    _ -> []
  end

  defp load_recent_shoots(_scope, nil), do: []
  defp load_recent_shoots(scope, photographer) do
    Scheduling.list_recent_shoots_for_photographer(scope, photographer.id, 10)
  rescue
    _ -> []
  end

  defp calculate_earnings(nil), do: %{this_week: Decimal.new(0), this_month: Decimal.new(0), week_shoots: 0, month_shoots: 0}
  defp calculate_earnings(_photographer) do
    # Placeholder - would calculate from completed shoots
    %{
      this_week: Decimal.new("450.00"),
      this_month: Decimal.new("2340.00"),
      week_shoots: 3,
      month_shoots: 15
    }
  end

  defp load_territories(nil), do: []
  defp load_territories(photographer) do
    photographer.territories || []
  rescue
    _ -> []
  end

  defp has_shoots?(date, shoots) do
    Enum.any?(shoots, fn shoot -> shoot.scheduled_date == date end)
  end

  defp format_date(date) do
    Calendar.strftime(date, "%B %d, %Y")
  end

  defp format_time(nil), do: "--:--"
  defp format_time(%Time{} = time), do: Calendar.strftime(time, "%I:%M")

  defp format_time_period(nil), do: ""
  defp format_time_period(%Time{} = time) do
    if time.hour < 12, do: "AM", else: "PM"
  end

  defp format_currency(%Decimal{} = amount) do
    "$#{Decimal.round(amount, 2)}"
  end
  defp format_currency(_), do: "$0.00"

  defp truncate_address(nil), do: ""
  defp truncate_address(address) when byte_size(address) > 40 do
    String.slice(address, 0, 40) <> "..."
  end
  defp truncate_address(address), do: address
end
