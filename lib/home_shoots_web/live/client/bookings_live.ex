defmodule HomeShootsWeb.Client.BookingsLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.{Commerce, Accounts}

  @impl true
  def mount(_params, _session, socket) do
    scope = socket.assigns.current_scope
    client = get_client(scope)

    {:ok,
     socket
     |> assign(:page_title, "My Bookings")
     |> assign(:client, client)
     |> assign(:filter, "all")
     |> assign(:bookings, load_bookings(scope, client, "all"))
     |> assign(:selected_booking, nil)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.client flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="space-y-6">
        <!-- Header with Actions -->
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
          <div>
            <p class="text-slate-500 dark:text-slate-400">
              Manage and track all your photography bookings
            </p>
          </div>
          <.link
            href={~p"/book"}
            class="inline-flex items-center gap-2 px-5 py-2.5 bg-gradient-to-r from-blue-500 to-indigo-600 text-white rounded-xl font-medium hover:from-blue-600 hover:to-indigo-700 transition-all shadow-lg shadow-blue-500/25"
          >
            <.icon name="hero-plus" class="size-4" />
            Book New Shoot
          </.link>
        </div>

        <!-- Filters -->
        <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 p-4">
          <div class="flex flex-wrap gap-2">
            <.filter_button label="All" value="all" current={@filter} count={count_by_filter(@bookings, "all")} />
            <.filter_button label="Upcoming" value="upcoming" current={@filter} count={count_by_filter(@bookings, "upcoming")} />
            <.filter_button label="Pending" value="pending" current={@filter} count={count_by_filter(@bookings, "pending")} />
            <.filter_button label="Completed" value="completed" current={@filter} count={count_by_filter(@bookings, "completed")} />
            <.filter_button label="Cancelled" value="cancelled" current={@filter} count={count_by_filter(@bookings, "cancelled")} />
          </div>
        </div>

        <!-- Bookings Grid -->
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <!-- Bookings List -->
          <div class="lg:col-span-2">
            <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden">
              <%= if Enum.empty?(@bookings) do %>
                <div class="px-6 py-16 text-center">
                  <div class="w-24 h-24 mx-auto bg-gradient-to-br from-slate-100 to-slate-200 dark:from-slate-700 dark:to-slate-600 rounded-3xl flex items-center justify-center mb-6">
                    <.icon name="hero-camera" class="size-12 text-slate-400 dark:text-slate-500" />
                  </div>
                  <h3 class="text-xl font-semibold text-slate-800 dark:text-white">No bookings found</h3>
                  <p class="text-slate-500 dark:text-slate-400 mt-2 max-w-md mx-auto">
                    <%= if @filter == "all" do %>
                      You haven't made any bookings yet. Book your first photography session today!
                    <% else %>
                      No bookings match the selected filter.
                    <% end %>
                  </p>
                  <%= if @filter == "all" do %>
                    <.link
                      href={~p"/book"}
                      class="inline-flex items-center gap-2 mt-6 px-6 py-3 bg-gradient-to-r from-blue-500 to-indigo-600 text-white rounded-xl font-medium hover:from-blue-600 hover:to-indigo-700 transition-all"
                    >
                      <.icon name="hero-camera" class="size-5" />
                      Book Your First Shoot
                    </.link>
                  <% end %>
                </div>
              <% else %>
                <div class="divide-y divide-slate-100 dark:divide-slate-700/50">
                  <.booking_row
                    :for={booking <- @bookings}
                    booking={booking}
                    selected={@selected_booking && @selected_booking.id == booking.id}
                  />
                </div>
              <% end %>
            </div>
          </div>

          <!-- Booking Details Sidebar -->
          <div class="lg:col-span-1">
            <%= if @selected_booking do %>
              <.booking_details booking={@selected_booking} />
            <% else %>
              <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 p-8 text-center">
                <div class="w-16 h-16 mx-auto bg-slate-100 dark:bg-slate-700 rounded-2xl flex items-center justify-center mb-4">
                  <.icon name="hero-document-text" class="size-8 text-slate-400 dark:text-slate-500" />
                </div>
                <h4 class="font-semibold text-slate-800 dark:text-white">Booking Details</h4>
                <p class="text-sm text-slate-500 dark:text-slate-400 mt-2">
                  Select a booking to view its details
                </p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </Layouts.client>
    """
  end

  # Components

  defp filter_button(assigns) do
    ~H"""
    <button
      phx-click="filter"
      phx-value-filter={@value}
      class={[
        "px-4 py-2 rounded-xl text-sm font-medium transition-all flex items-center gap-2",
        @value == @current && "bg-gradient-to-r from-blue-500 to-indigo-600 text-white shadow-lg shadow-blue-500/25",
        @value != @current && "bg-slate-100 dark:bg-slate-700 text-slate-600 dark:text-slate-300 hover:bg-slate-200 dark:hover:bg-slate-600"
      ]}
    >
      {@label}
      <%= if @count > 0 do %>
        <span class={[
          "px-1.5 py-0.5 rounded-full text-xs",
          @value == @current && "bg-white/20 text-white",
          @value != @current && "bg-slate-200 dark:bg-slate-600 text-slate-500 dark:text-slate-400"
        ]}>
          {@count}
        </span>
      <% end %>
    </button>
    """
  end

  defp booking_row(assigns) do
    ~H"""
    <button
      phx-click="select_booking"
      phx-value-id={@booking.id}
      class={[
        "w-full px-6 py-5 text-left transition-all",
        @selected && "bg-blue-50 dark:bg-blue-900/20",
        !@selected && "hover:bg-slate-50 dark:hover:bg-slate-700/30"
      ]}
    >
      <div class="flex items-start gap-4">
        <!-- Date/Status Visual -->
        <div class="flex-shrink-0">
          <div class={[
            "w-14 h-14 rounded-xl flex flex-col items-center justify-center",
            booking_date_bg(@booking)
          ]}>
            <span class="text-lg font-bold">{format_day(@booking.shoot)}</span>
            <span class="text-[10px] uppercase tracking-wider opacity-75">{format_month_short(@booking.shoot)}</span>
          </div>
        </div>

        <!-- Content -->
        <div class="flex-1 min-w-0">
          <div class="flex items-center gap-2 mb-1">
            <.order_status_badge status={@booking.status} />
            <%= if has_shoot_today?(@booking) do %>
              <span class="px-2 py-0.5 rounded-full text-xs font-medium bg-amber-100 dark:bg-amber-900/30 text-amber-700 dark:text-amber-300">
                Today
              </span>
            <% end %>
          </div>

          <h4 class="font-medium text-slate-800 dark:text-white truncate">
            {short_address(@booking)}
          </h4>

          <div class="flex items-center gap-3 mt-2 text-sm text-slate-500 dark:text-slate-400">
            <span class="flex items-center gap-1">
              <.icon name="hero-clock" class="size-4" />
              {format_time(@booking.shoot)}
            </span>
            <span class="flex items-center gap-1">
              <.icon name="hero-banknotes" class="size-4" />
              {format_price(@booking.total_amount)}
            </span>
          </div>
        </div>

        <!-- Arrow -->
        <div class="flex-shrink-0 self-center">
          <.icon name="hero-chevron-right" class={[
            "size-5 transition-colors",
            @selected && "text-blue-600 dark:text-blue-400",
            !@selected && "text-slate-400 dark:text-slate-500"
          ]} />
        </div>
      </div>
    </button>
    """
  end

  defp booking_details(assigns) do
    ~H"""
    <div class="bg-white dark:bg-slate-800 rounded-2xl shadow-xl shadow-slate-200/50 dark:shadow-none border border-slate-200/50 dark:border-slate-700/50 overflow-hidden sticky top-24">
      <!-- Header -->
      <div class="px-6 py-4 border-b border-slate-200/50 dark:border-slate-700/50 bg-gradient-to-r from-blue-50 to-indigo-50 dark:from-blue-900/20 dark:to-indigo-900/20">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-xs uppercase tracking-wider text-blue-600 dark:text-blue-400 font-semibold">
              Order #{@booking.order_number}
            </p>
            <.order_status_badge status={@booking.status} />
          </div>
          <button
            phx-click="close_details"
            class="p-2 rounded-lg hover:bg-white/50 dark:hover:bg-slate-700 text-slate-500 dark:text-slate-400 transition-colors"
          >
            <.icon name="hero-x-mark" class="size-5" />
          </button>
        </div>
      </div>

      <!-- Content -->
      <div class="p-6 space-y-6">
        <!-- Property -->
        <div>
          <h4 class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-semibold mb-2">
            Property Address
          </h4>
          <p class="text-slate-800 dark:text-white font-medium">{@booking.property_address}</p>
          <p class="text-sm text-slate-500 dark:text-slate-400">
            {@booking.property_city}, {@booking.property_state} {@booking.property_zip}
          </p>
        </div>

        <!-- Schedule -->
        <div>
          <h4 class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-semibold mb-2">
            Scheduled Time
          </h4>
          <div class="flex items-center gap-3">
            <div class="p-2 bg-blue-100 dark:bg-blue-900/30 rounded-lg">
              <.icon name="hero-calendar" class="size-5 text-blue-600 dark:text-blue-400" />
            </div>
            <div>
              <p class="font-medium text-slate-800 dark:text-white">{format_full_date(@booking.shoot)}</p>
              <p class="text-sm text-slate-500 dark:text-slate-400">{format_time(@booking.shoot)}</p>
            </div>
          </div>
        </div>

        <!-- Order Status Timeline -->
        <div>
          <h4 class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-semibold mb-3">
            Order Progress
          </h4>
          <.status_timeline status={@booking.status} />
        </div>

        <!-- Pricing -->
        <div>
          <h4 class="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400 font-semibold mb-2">
            Order Total
          </h4>
          <div class="space-y-2">
            <div class="flex items-center justify-between text-sm">
              <span class="text-slate-500 dark:text-slate-400">Subtotal</span>
              <span class="text-slate-700 dark:text-slate-200">{format_price(@booking.subtotal)}</span>
            </div>
            <%= if @booking.adjustments_total && Decimal.compare(@booking.adjustments_total, Decimal.new(0)) != :eq do %>
              <div class="flex items-center justify-between text-sm">
                <span class="text-slate-500 dark:text-slate-400">Adjustments</span>
                <span class={[
                  Decimal.negative?(@booking.adjustments_total) && "text-green-600 dark:text-green-400",
                  !Decimal.negative?(@booking.adjustments_total) && "text-slate-700 dark:text-slate-200"
                ]}>
                  {format_adjustment(@booking.adjustments_total)}
                </span>
              </div>
            <% end %>
            <div class="h-px bg-slate-200 dark:bg-slate-700"></div>
            <div class="flex items-center justify-between">
              <span class="font-semibold text-slate-800 dark:text-white">Total</span>
              <span class="text-lg font-bold text-slate-800 dark:text-white">{format_price(@booking.total_amount)}</span>
            </div>
          </div>
        </div>

        <!-- Actions -->
        <div class="pt-2 space-y-2">
          <%= if @booking.status == "completed" do %>
            <button class="w-full py-3 px-4 rounded-xl bg-gradient-to-r from-blue-500 to-indigo-600 text-white font-medium hover:from-blue-600 hover:to-indigo-700 transition-all shadow-lg shadow-blue-500/25 flex items-center justify-center gap-2">
              <.icon name="hero-photo" class="size-5" />
              View Photos
            </button>
          <% end %>

          <%= if @booking.status in ["draft", "pending"] do %>
            <button
              phx-click="cancel_booking"
              phx-value-id={@booking.id}
              class="w-full py-2 px-4 rounded-xl border border-red-200 dark:border-red-800 text-red-600 dark:text-red-400 font-medium hover:bg-red-50 dark:hover:bg-red-900/20 transition-colors"
            >
              Cancel Booking
            </button>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp status_timeline(assigns) do
    steps = [
      %{key: "pending", label: "Order Placed", icon: "hero-clipboard-document"},
      %{key: "confirmed", label: "Confirmed", icon: "hero-check-circle"},
      %{key: "completed", label: "Completed", icon: "hero-camera"}
    ]

    current_step = case assigns.status do
      "pending" -> 0
      "confirmed" -> 1
      "completed" -> 2
      _ -> -1
    end

    assigns = assign(assigns, :steps, steps) |> assign(:current_step, current_step)

    ~H"""
    <div class="relative">
      <div class="absolute top-5 left-5 bottom-5 w-0.5 bg-slate-200 dark:bg-slate-700"></div>

      <div class="space-y-4">
        <div :for={{step, idx} <- Enum.with_index(@steps)} class="relative flex items-start gap-4">
          <div class={[
            "relative z-10 w-10 h-10 rounded-full flex items-center justify-center",
            idx <= @current_step && "bg-gradient-to-br from-blue-500 to-indigo-600",
            idx > @current_step && "bg-slate-200 dark:bg-slate-700"
          ]}>
            <.icon name={step.icon} class={[
              "size-5",
              idx <= @current_step && "text-white",
              idx > @current_step && "text-slate-400 dark:text-slate-500"
            ]} />
          </div>

          <div class="pt-2">
            <p class={[
              "font-medium",
              idx <= @current_step && "text-slate-800 dark:text-white",
              idx > @current_step && "text-slate-400 dark:text-slate-500"
            ]}>
              {step.label}
            </p>
          </div>
        </div>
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

  # Helpers

  defp booking_date_bg(%{status: "completed"}), do: "bg-slate-100 dark:bg-slate-700 text-slate-600 dark:text-slate-300"
  defp booking_date_bg(%{status: "cancelled"}), do: "bg-red-100 dark:bg-red-900/30 text-red-600 dark:text-red-400"
  defp booking_date_bg(_), do: "bg-blue-100 dark:bg-blue-900/30 text-blue-600 dark:text-blue-400"

  defp order_status_styles("draft"), do: {"bg-slate-100 dark:bg-slate-700", "text-slate-600 dark:text-slate-300", "Draft"}
  defp order_status_styles("pending"), do: {"bg-amber-100 dark:bg-amber-900/30", "text-amber-700 dark:text-amber-300", "Pending"}
  defp order_status_styles("confirmed"), do: {"bg-blue-100 dark:bg-blue-900/30", "text-blue-700 dark:text-blue-300", "Confirmed"}
  defp order_status_styles("completed"), do: {"bg-green-100 dark:bg-green-900/30", "text-green-700 dark:text-green-300", "Completed"}
  defp order_status_styles("cancelled"), do: {"bg-red-100 dark:bg-red-900/30", "text-red-700 dark:text-red-300", "Cancelled"}
  defp order_status_styles(_), do: {"bg-slate-100 dark:bg-slate-700", "text-slate-600 dark:text-slate-300", "Unknown"}

  defp count_by_filter(_bookings, "all"), do: 0  # Would count all
  defp count_by_filter(_bookings, _filter), do: 0  # Would count by status

  defp has_shoot_today?(%{shoot: %{scheduled_date: date}}) when not is_nil(date) do
    date == Date.utc_today()
  end
  defp has_shoot_today?(_), do: false

  # Event Handlers

  @impl true
  def handle_event("filter", %{"filter" => filter}, socket) do
    scope = socket.assigns.current_scope
    bookings = load_bookings(scope, socket.assigns.client, filter)

    {:noreply,
     socket
     |> assign(:filter, filter)
     |> assign(:bookings, bookings)
     |> assign(:selected_booking, nil)}
  end

  @impl true
  def handle_event("select_booking", %{"id" => id}, socket) do
    booking = Enum.find(socket.assigns.bookings, &(&1.id == id))
    {:noreply, assign(socket, :selected_booking, booking)}
  end

  @impl true
  def handle_event("close_details", _params, socket) do
    {:noreply, assign(socket, :selected_booking, nil)}
  end

  @impl true
  def handle_event("cancel_booking", %{"id" => id}, socket) do
    scope = socket.assigns.current_scope
    case Commerce.cancel_order(scope, id) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Booking cancelled successfully")
         |> assign(:bookings, load_bookings(scope, socket.assigns.client, socket.assigns.filter))
         |> assign(:selected_booking, nil)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not cancel booking")}
    end
  end

  # Private Functions

  defp get_client(%{user: user} = scope) do
    Accounts.get_client_by_user(scope, user.id)
  rescue
    _ -> nil
  end

  defp load_bookings(_scope, nil, _filter), do: []
  defp load_bookings(scope, client, filter) do
    Commerce.list_orders_for_client(scope, client.id, filter)
  rescue
    _ -> []
  end

  defp format_day(%{scheduled_date: date}) when not is_nil(date), do: date.day
  defp format_day(_), do: "--"

  defp format_month_short(%{scheduled_date: date}) when not is_nil(date) do
    Calendar.strftime(date, "%b")
  end
  defp format_month_short(_), do: ""

  defp format_time(%{scheduled_time: time}) when not is_nil(time) do
    Calendar.strftime(time, "%I:%M %p")
  end
  defp format_time(_), do: "TBD"

  defp format_full_date(%{scheduled_date: date}) when not is_nil(date) do
    Calendar.strftime(date, "%A, %B %d, %Y")
  end
  defp format_full_date(_), do: "Date TBD"

  defp short_address(%{property_address: addr}) when not is_nil(addr) and addr != "", do: addr
  defp short_address(_), do: "Address TBD"

  defp format_price(nil), do: "$0.00"
  defp format_price(%Decimal{} = amount), do: "$#{Decimal.round(amount, 2)}"
  defp format_price(_), do: "$0.00"

  defp format_adjustment(%Decimal{} = amount) do
    if Decimal.negative?(amount) do
      "-$#{Decimal.abs(amount) |> Decimal.round(2)}"
    else
      "+$#{Decimal.round(amount, 2)}"
    end
  end
  defp format_adjustment(_), do: "$0.00"
end
