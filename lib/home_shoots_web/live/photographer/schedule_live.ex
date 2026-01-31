defmodule HomeShootsWeb.Photographer.ScheduleLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.{Scheduling, Accounts}

  @impl true
  def mount(_params, _session, socket) do
    scope = socket.assigns.current_scope
    photographer = get_photographer(scope)
    today = Date.utc_today()

    {:ok,
     socket
     |> assign(:page_title, "Schedule")
     |> assign(:photographer, photographer)
     |> assign(:today, today)
     |> assign(:current_month, today)
     |> assign(:selected_date, today)
     |> assign(:shoots, load_month_shoots(scope, photographer, today))
     |> assign(:selected_shoot, nil)
     |> assign(:view_mode, :month)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.photographer flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
        <!-- Calendar -->
        <div class="lg:col-span-2">
          <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
            <!-- Calendar Header -->
            <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50">
              <div class="flex items-center justify-between">
                <div class="flex items-center gap-4">
                  <h2 class="text-xl font-bold text-slate-800 dark:text-white">
                    {Calendar.strftime(@current_month, "%B %Y")}
                  </h2>
                  <div class="flex items-center gap-1">
                    <button
                      phx-click="prev_month"
                      class="p-2 rounded-lg hover:bg-slate-100 dark:hover:bg-slate-700 text-slate-600 dark:text-slate-400 transition-colors"
                    >
                      <.icon name="hero-chevron-left" class="size-5" />
                    </button>
                    <button
                      phx-click="today"
                      class="px-3 py-1.5 rounded-lg text-sm font-medium bg-slate-100 dark:bg-slate-700 text-slate-700 dark:text-slate-300 hover:bg-slate-200 dark:hover:bg-slate-600 transition-colors"
                    >
                      Today
                    </button>
                    <button
                      phx-click="next_month"
                      class="p-2 rounded-lg hover:bg-slate-100 dark:hover:bg-slate-700 text-slate-600 dark:text-slate-400 transition-colors"
                    >
                      <.icon name="hero-chevron-right" class="size-5" />
                    </button>
                  </div>
                </div>

                <div class="flex items-center gap-2">
                  <button
                    phx-click="set_view"
                    phx-value-mode="month"
                    class={"px-3 py-1.5 rounded-lg text-sm font-medium transition-colors #{if @view_mode == :month, do: "bg-amber-100 dark:bg-amber-900/30 text-amber-700 dark:text-amber-300", else: "text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-700"}"}
                  >
                    Month
                  </button>
                  <button
                    phx-click="set_view"
                    phx-value-mode="week"
                    class={"px-3 py-1.5 rounded-lg text-sm font-medium transition-colors #{if @view_mode == :week, do: "bg-amber-100 dark:bg-amber-900/30 text-amber-700 dark:text-amber-300", else: "text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-700"}"}
                  >
                    Week
                  </button>
                </div>
              </div>
            </div>

            <!-- Calendar Grid -->
            <div class="p-6">
              <%= if @view_mode == :month do %>
                <.month_view
                  current_month={@current_month}
                  today={@today}
                  selected_date={@selected_date}
                  shoots={@shoots}
                />
              <% else %>
                <.week_view
                  selected_date={@selected_date}
                  today={@today}
                  shoots={@shoots}
                />
              <% end %>
            </div>
          </div>
        </div>

        <!-- Sidebar - Day Details -->
        <div class="space-y-6">
          <!-- Selected Date Info -->
          <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
            <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50 bg-gradient-to-r from-amber-50 to-orange-50 dark:from-amber-900/20 dark:to-orange-900/20">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-xs uppercase tracking-wider text-amber-600 dark:text-amber-400 font-semibold">
                    {Calendar.strftime(@selected_date, "%A")}
                  </p>
                  <p class="text-2xl font-bold text-slate-800 dark:text-white mt-1">
                    {Calendar.strftime(@selected_date, "%B %d")}
                  </p>
                </div>
                <%= if @selected_date == @today do %>
                  <span class="px-3 py-1 rounded-full text-xs font-medium bg-amber-100 dark:bg-amber-900/30 text-amber-700 dark:text-amber-300">
                    Today
                  </span>
                <% end %>
              </div>
            </div>

            <div class="divide-y divide-slate-100 dark:divide-slate-700/50">
              <% day_shoots = get_shoots_for_date(@shoots, @selected_date) %>
              <%= if Enum.empty?(day_shoots) do %>
                <div class="px-6 py-12 text-center">
                  <div class="w-16 h-16 mx-auto bg-slate-100 dark:bg-slate-700 rounded-full flex items-center justify-center mb-4">
                    <.icon name="hero-calendar" class="size-8 text-slate-400" />
                  </div>
                  <p class="text-slate-500 dark:text-slate-400 font-medium">No shoots scheduled</p>
                  <p class="text-sm text-slate-400 dark:text-slate-500 mt-1">This day is clear</p>
                </div>
              <% else %>
                <.day_shoot_item
                  :for={shoot <- day_shoots}
                  shoot={shoot}
                  selected={@selected_shoot && @selected_shoot.id == shoot.id}
                />
              <% end %>
            </div>
          </div>

          <!-- Shoot Details Modal -->
          <%= if @selected_shoot do %>
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50 flex items-center justify-between">
                <h3 class="font-semibold text-slate-800 dark:text-white">Shoot Details</h3>
                <button
                  phx-click="close_details"
                  class="p-1 rounded-lg hover:bg-slate-100 dark:hover:bg-slate-700 text-slate-500 dark:text-slate-400"
                >
                  <.icon name="hero-x-mark" class="size-5" />
                </button>
              </div>

              <div class="p-6 space-y-4">
                <div>
                  <p class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-medium">Address</p>
                  <p class="text-sm text-slate-800 dark:text-white mt-1 font-medium">{@selected_shoot.address}</p>
                </div>

                <div class="grid grid-cols-2 gap-4">
                  <div>
                    <p class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-medium">Time</p>
                    <p class="text-sm text-slate-800 dark:text-white mt-1 font-medium">{format_time(@selected_shoot.scheduled_time)}</p>
                  </div>
                  <div>
                    <p class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-medium">Duration</p>
                    <p class="text-sm text-slate-800 dark:text-white mt-1 font-medium">{@selected_shoot.duration_minutes} min</p>
                  </div>
                </div>

                <div>
                  <p class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-medium">Status</p>
                  <div class="mt-2">
                    <.status_badge status={@selected_shoot.status} />
                  </div>
                </div>

                <%= if @selected_shoot.is_twilight do %>
                  <div class="p-3 rounded-xl bg-purple-50 dark:bg-purple-900/20 border border-purple-200 dark:border-purple-800">
                    <div class="flex items-center gap-2">
                      <.icon name="hero-moon" class="size-5 text-purple-600 dark:text-purple-400" />
                      <span class="text-sm font-medium text-purple-700 dark:text-purple-300">Twilight Shoot</span>
                    </div>
                    <%= if @selected_shoot.sunset_time do %>
                      <p class="text-xs text-purple-600 dark:text-purple-400 mt-1">
                        Sunset at {format_time(@selected_shoot.sunset_time)}
                      </p>
                    <% end %>
                  </div>
                <% end %>

                <div class="pt-4 flex gap-2">
                  <%= if @selected_shoot.status == "scheduled" || @selected_shoot.status == "confirmed" do %>
                    <button
                      phx-click="start_shoot"
                      phx-value-id={@selected_shoot.id}
                      class="flex-1 py-2 px-4 rounded-xl bg-gradient-to-r from-amber-400 to-orange-500 text-white font-medium hover:from-amber-500 hover:to-orange-600 transition-all shadow-lg shadow-amber-400/30"
                    >
                      Start Shoot
                    </button>
                  <% end %>
                  <%= if @selected_shoot.status == "in_progress" do %>
                    <button
                      phx-click="complete_shoot"
                      phx-value-id={@selected_shoot.id}
                      class="flex-1 py-2 px-4 rounded-xl bg-gradient-to-r from-green-400 to-emerald-500 text-white font-medium hover:from-green-500 hover:to-emerald-600 transition-all shadow-lg shadow-green-400/30"
                    >
                      Complete Shoot
                    </button>
                  <% end %>
                </div>
              </div>
            </div>
          <% end %>

          <!-- Legend -->
          <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 p-6">
            <h3 class="font-semibold text-slate-800 dark:text-white mb-4">Legend</h3>
            <div class="space-y-3">
              <div class="flex items-center gap-3">
                <div class="w-3 h-3 rounded-full bg-blue-400"></div>
                <span class="text-sm text-slate-600 dark:text-slate-400">Scheduled</span>
              </div>
              <div class="flex items-center gap-3">
                <div class="w-3 h-3 rounded-full bg-green-400"></div>
                <span class="text-sm text-slate-600 dark:text-slate-400">Confirmed</span>
              </div>
              <div class="flex items-center gap-3">
                <div class="w-3 h-3 rounded-full bg-amber-400"></div>
                <span class="text-sm text-slate-600 dark:text-slate-400">In Progress</span>
              </div>
              <div class="flex items-center gap-3">
                <div class="w-3 h-3 rounded-full bg-slate-400"></div>
                <span class="text-sm text-slate-600 dark:text-slate-400">Completed</span>
              </div>
              <div class="flex items-center gap-3">
                <div class="w-3 h-3 rounded-full bg-purple-400"></div>
                <span class="text-sm text-slate-600 dark:text-slate-400">Twilight</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </Layouts.photographer>
    """
  end

  # Components

  defp month_view(assigns) do
    first_day = Date.beginning_of_month(assigns.current_month)
    last_day = Date.end_of_month(assigns.current_month)

    # Get the Monday of the week containing the first day
    start_date = Date.beginning_of_week(first_day, :monday)
    # Get the Sunday of the week containing the last day
    end_date = Date.end_of_week(last_day, :monday)

    # Generate all dates in the calendar view
    dates = Date.range(start_date, end_date) |> Enum.to_list()

    assigns = assign(assigns, :dates, dates)

    ~H"""
    <div>
      <!-- Day Headers -->
      <div class="grid grid-cols-7 mb-2">
        <div :for={day <- ~w(Mon Tue Wed Thu Fri Sat Sun)} class="py-2 text-center text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
          {day}
        </div>
      </div>

      <!-- Calendar Days -->
      <div class="grid grid-cols-7 gap-1">
        <.calendar_day
          :for={date <- @dates}
          date={date}
          current_month={@current_month}
          today={@today}
          selected_date={@selected_date}
          shoots={get_shoots_for_date(@shoots, date)}
        />
      </div>
    </div>
    """
  end

  defp calendar_day(assigns) do
    is_current_month = assigns.date.month == assigns.current_month.month
    is_today = assigns.date == assigns.today
    is_selected = assigns.date == assigns.selected_date
    has_shoots = length(assigns.shoots) > 0

    assigns =
      assigns
      |> assign(:is_current_month, is_current_month)
      |> assign(:is_today, is_today)
      |> assign(:is_selected, is_selected)
      |> assign(:has_shoots, has_shoots)

    ~H"""
    <button
      phx-click="select_date"
      phx-value-date={Date.to_iso8601(@date)}
      class={[
        "relative aspect-square p-1 rounded-xl transition-all flex flex-col items-center justify-start pt-2",
        @is_selected && "ring-2 ring-amber-400 ring-offset-2 dark:ring-offset-slate-800",
        @is_today && "bg-gradient-to-br from-amber-400 to-orange-500 text-white shadow-lg shadow-amber-400/30",
        !@is_today && @is_current_month && "hover:bg-slate-100 dark:hover:bg-slate-700",
        !@is_today && !@is_current_month && "text-slate-300 dark:text-slate-600"
      ]}
    >
      <span class={[
        "text-sm font-medium",
        @is_today && "text-white",
        !@is_today && @is_current_month && "text-slate-700 dark:text-slate-200",
        !@is_today && !@is_current_month && "text-slate-300 dark:text-slate-600"
      ]}>
        {@date.day}
      </span>

      <%= if @has_shoots && @is_current_month do %>
        <div class="flex gap-0.5 mt-1 flex-wrap justify-center max-w-full">
          <div
            :for={shoot <- Enum.take(@shoots, 3)}
            class={[
              "w-1.5 h-1.5 rounded-full",
              shoot_dot_color(shoot)
            ]}
          />
          <%= if length(@shoots) > 3 do %>
            <span class="text-[8px] text-slate-500 dark:text-slate-400">+{length(@shoots) - 3}</span>
          <% end %>
        </div>
      <% end %>
    </button>
    """
  end

  defp week_view(assigns) do
    week_start = Date.beginning_of_week(assigns.selected_date, :monday)
    week_days = Enum.map(0..6, fn i -> Date.add(week_start, i) end)
    assigns = assign(assigns, :week_days, week_days)

    ~H"""
    <div class="space-y-2">
      <div :for={day <- @week_days} class="flex gap-4">
        <div class={[
          "w-20 flex-shrink-0 py-3 text-center rounded-xl",
          day == @today && "bg-gradient-to-br from-amber-400 to-orange-500",
          day != @today && "bg-slate-50 dark:bg-slate-700/50"
        ]}>
          <div class={[
            "text-xs font-medium uppercase",
            day == @today && "text-white/80",
            day != @today && "text-slate-500 dark:text-slate-400"
          ]}>
            {Calendar.strftime(day, "%a")}
          </div>
          <div class={[
            "text-lg font-bold",
            day == @today && "text-white",
            day != @today && "text-slate-700 dark:text-slate-200"
          ]}>
            {day.day}
          </div>
        </div>

        <div class="flex-1 py-2">
          <% day_shoots = get_shoots_for_date(@shoots, day) %>
          <%= if Enum.empty?(day_shoots) do %>
            <div class="h-full flex items-center">
              <span class="text-sm text-slate-400 dark:text-slate-500">No shoots</span>
            </div>
          <% else %>
            <div class="space-y-1">
              <button
                :for={shoot <- day_shoots}
                phx-click="select_shoot"
                phx-value-id={shoot.id}
                class={[
                  "w-full text-left px-3 py-2 rounded-lg text-sm transition-all",
                  shoot_bg_color(shoot)
                ]}
              >
                <span class="font-medium">{format_time(shoot.scheduled_time)}</span>
                <span class="text-xs opacity-75 ml-2">{truncate(shoot.address, 30)}</span>
              </button>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp day_shoot_item(assigns) do
    ~H"""
    <button
      phx-click="select_shoot"
      phx-value-id={@shoot.id}
      class={[
        "w-full px-6 py-4 text-left transition-colors",
        @selected && "bg-amber-50 dark:bg-amber-900/20",
        !@selected && "hover:bg-slate-50 dark:hover:bg-slate-700/30"
      ]}
    >
      <div class="flex items-start gap-4">
        <div class={[
          "w-1 h-12 rounded-full flex-shrink-0",
          shoot_bar_color(@shoot)
        ]}></div>

        <div class="flex-1 min-w-0">
          <div class="flex items-center justify-between mb-1">
            <span class="font-semibold text-slate-800 dark:text-white">{format_time(@shoot.scheduled_time)}</span>
            <.status_badge status={@shoot.status} />
          </div>
          <p class="text-sm text-slate-600 dark:text-slate-300 truncate">{@shoot.address}</p>
          <p class="text-xs text-slate-500 dark:text-slate-400 mt-1">{@shoot.duration_minutes} minutes</p>
        </div>
      </div>
    </button>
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

  # Helpers

  defp shoot_dot_color(%{status: "in_progress"}), do: "bg-amber-400"
  defp shoot_dot_color(%{status: "completed"}), do: "bg-slate-400"
  defp shoot_dot_color(%{status: "confirmed"}), do: "bg-green-400"
  defp shoot_dot_color(%{is_twilight: true}), do: "bg-purple-400"
  defp shoot_dot_color(_), do: "bg-blue-400"

  defp shoot_bg_color(%{status: "in_progress"}), do: "bg-amber-100 dark:bg-amber-900/30 text-amber-800 dark:text-amber-200"
  defp shoot_bg_color(%{status: "completed"}), do: "bg-slate-100 dark:bg-slate-700 text-slate-600 dark:text-slate-300"
  defp shoot_bg_color(%{status: "confirmed"}), do: "bg-green-100 dark:bg-green-900/30 text-green-800 dark:text-green-200"
  defp shoot_bg_color(%{is_twilight: true}), do: "bg-purple-100 dark:bg-purple-900/30 text-purple-800 dark:text-purple-200"
  defp shoot_bg_color(_), do: "bg-blue-100 dark:bg-blue-900/30 text-blue-800 dark:text-blue-200"

  defp shoot_bar_color(%{status: "in_progress"}), do: "bg-amber-400"
  defp shoot_bar_color(%{status: "completed"}), do: "bg-slate-400"
  defp shoot_bar_color(%{status: "confirmed"}), do: "bg-green-400"
  defp shoot_bar_color(%{is_twilight: true}), do: "bg-purple-400"
  defp shoot_bar_color(_), do: "bg-blue-400"

  defp status_styles("scheduled"), do: {"bg-blue-100 dark:bg-blue-900/30", "text-blue-700 dark:text-blue-300", "Scheduled"}
  defp status_styles("confirmed"), do: {"bg-green-100 dark:bg-green-900/30", "text-green-700 dark:text-green-300", "Confirmed"}
  defp status_styles("in_progress"), do: {"bg-amber-100 dark:bg-amber-900/30", "text-amber-700 dark:text-amber-300", "In Progress"}
  defp status_styles("completed"), do: {"bg-slate-100 dark:bg-slate-700", "text-slate-600 dark:text-slate-300", "Completed"}
  defp status_styles("cancelled"), do: {"bg-red-100 dark:bg-red-900/30", "text-red-700 dark:text-red-300", "Cancelled"}
  defp status_styles(_), do: {"bg-slate-100 dark:bg-slate-700", "text-slate-600 dark:text-slate-300", "Unknown"}

  defp get_shoots_for_date(shoots, date) do
    Enum.filter(shoots, fn shoot -> shoot.scheduled_date == date end)
    |> Enum.sort_by(& &1.scheduled_time)
  end

  # Event Handlers

  @impl true
  def handle_event("prev_month", _params, socket) do
    scope = socket.assigns.current_scope
    new_month = Date.add(socket.assigns.current_month, -30)
    new_month = Date.beginning_of_month(new_month)

    {:noreply,
     socket
     |> assign(:current_month, new_month)
     |> assign(:shoots, load_month_shoots(scope, socket.assigns.photographer, new_month))}
  end

  @impl true
  def handle_event("next_month", _params, socket) do
    scope = socket.assigns.current_scope
    new_month = Date.add(socket.assigns.current_month, 32)
    new_month = Date.beginning_of_month(new_month)

    {:noreply,
     socket
     |> assign(:current_month, new_month)
     |> assign(:shoots, load_month_shoots(scope, socket.assigns.photographer, new_month))}
  end

  @impl true
  def handle_event("today", _params, socket) do
    scope = socket.assigns.current_scope
    today = Date.utc_today()

    {:noreply,
     socket
     |> assign(:current_month, today)
     |> assign(:selected_date, today)
     |> assign(:shoots, load_month_shoots(scope, socket.assigns.photographer, today))}
  end

  @impl true
  def handle_event("set_view", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :view_mode, String.to_existing_atom(mode))}
  end

  @impl true
  def handle_event("select_date", %{"date" => date_str}, socket) do
    {:ok, date} = Date.from_iso8601(date_str)
    {:noreply, assign(socket, :selected_date, date)}
  end

  @impl true
  def handle_event("select_shoot", %{"id" => shoot_id}, socket) do
    shoot = Enum.find(socket.assigns.shoots, &(&1.id == shoot_id))
    {:noreply, assign(socket, :selected_shoot, shoot)}
  end

  @impl true
  def handle_event("close_details", _params, socket) do
    {:noreply, assign(socket, :selected_shoot, nil)}
  end

  @impl true
  def handle_event("start_shoot", %{"id" => shoot_id}, socket) do
    scope = socket.assigns.current_scope
    case Scheduling.update_shoot_status(scope, shoot_id, "in_progress") do
      {:ok, updated_shoot} ->
        shoots = update_shoot_in_list(socket.assigns.shoots, updated_shoot)
        {:noreply,
         socket
         |> assign(:shoots, shoots)
         |> assign(:selected_shoot, updated_shoot)
         |> put_flash(:info, "Shoot started!")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not start shoot")}
    end
  end

  @impl true
  def handle_event("complete_shoot", %{"id" => shoot_id}, socket) do
    scope = socket.assigns.current_scope
    case Scheduling.update_shoot_status(scope, shoot_id, "completed") do
      {:ok, updated_shoot} ->
        shoots = update_shoot_in_list(socket.assigns.shoots, updated_shoot)
        {:noreply,
         socket
         |> assign(:shoots, shoots)
         |> assign(:selected_shoot, updated_shoot)
         |> put_flash(:info, "Shoot completed!")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not complete shoot")}
    end
  end

  # Private Functions

  defp get_photographer(%{user: user} = scope) do
    Accounts.get_photographer_by_user(scope, user.id)
  rescue
    _ -> nil
  end

  defp load_month_shoots(_scope, nil, _month), do: []
  defp load_month_shoots(scope, photographer, month) do
    first_day = Date.beginning_of_month(month)
    start_date = Date.beginning_of_week(first_day, :monday)

    last_day = Date.end_of_month(month)
    end_date = Date.end_of_week(last_day, :monday)

    Scheduling.list_shoots_for_photographer_range(scope, photographer.id, start_date, end_date)
  rescue
    _ -> []
  end

  defp update_shoot_in_list(shoots, updated_shoot) do
    Enum.map(shoots, fn shoot ->
      if shoot.id == updated_shoot.id, do: updated_shoot, else: shoot
    end)
  end

  defp format_time(nil), do: "--:--"
  defp format_time(%Time{} = time), do: Calendar.strftime(time, "%I:%M %p")

  defp truncate(nil, _len), do: ""
  defp truncate(str, len) when byte_size(str) <= len, do: str
  defp truncate(str, len), do: String.slice(str, 0, len) <> "..."
end
