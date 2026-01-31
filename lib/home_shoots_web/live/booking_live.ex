defmodule HomeShootsWeb.BookingLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.Catalog
  alias HomeShoots.Scheduling
  alias HomeShoots.Booking.{SlotFinder, PriceCalculator}

  @steps [:services, :add_ons, :schedule, :property, :review]

  @impl true
  def mount(_params, _session, socket) do
    # For public booking pages, use company from subdomain (current_scope may be guest)
    scope = socket.assigns.current_scope

    territories = Scheduling.list_territories(scope)
    products = Catalog.list_products(scope)
    add_ons = Catalog.list_add_ons(scope)

    {:ok,
     socket
     |> assign(:step, :services)
     |> assign(:steps, @steps)
     |> assign(:territories, territories)
     |> assign(:products, products)
     |> assign(:add_ons, add_ons)
     |> assign(:booking, %{
       territory_id: nil,
       product_ids: [],
       add_on_ids: [],
       booking_mode: :specific_time,
       shoot_date: nil,
       selected_slot: nil,
       property_address: "",
       property_city: "",
       property_state: "",
       property_zip: "",
       special_instructions: "",
       contact_name: "",
       contact_phone: "",
       contact_email: ""
     })
     |> assign(:available_slots, [])
     |> assign(:pricing, nil)
     |> assign(:loading, false)
     |> assign(:error, nil)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-base-200 py-8">
      <div class="max-w-4xl mx-auto px-4">
        <!-- Progress Steps -->
        <ul class="steps steps-horizontal w-full mb-8">
          <li :for={{step, index} <- Enum.with_index(@steps)}
              class={"step #{if step_completed?(@step, step, @steps), do: "step-primary"}"}>
            <%= step_label(step) %>
          </li>
        </ul>

        <!-- Error Display -->
        <div :if={@error} class="alert alert-error mb-4">
          <svg xmlns="http://www.w3.org/2000/svg" class="h-6 w-6 shrink-0 stroke-current" fill="none" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2m7-2a9 9 0 11-18 0 9 9 0 0118 0z" />
          </svg>
          <span><%= @error %></span>
        </div>

        <!-- Step Content -->
        <div class="card bg-base-100 shadow-xl">
          <div class="card-body">
            <%= case @step do %>
              <% :services -> %>
                <.services_step
                  territories={@territories}
                  products={@products}
                  booking={@booking}
                />
              <% :add_ons -> %>
                <.add_ons_step
                  add_ons={@add_ons}
                  booking={@booking}
                />
              <% :schedule -> %>
                <.schedule_step
                  booking={@booking}
                  available_slots={@available_slots}
                  loading={@loading}
                />
              <% :property -> %>
                <.property_step booking={@booking} />
              <% :review -> %>
                <.review_step
                  booking={@booking}
                  products={@products}
                  add_ons={@add_ons}
                  territories={@territories}
                  pricing={@pricing}
                />
            <% end %>

            <!-- Navigation -->
            <div class="card-actions justify-between mt-6 pt-4 border-t">
              <button
                :if={@step != :services}
                class="btn btn-ghost"
                phx-click="prev_step"
              >
                Back
              </button>
              <div :if={@step == :services}></div>

              <%= if @step == :review do %>
                <button class="btn btn-primary" phx-click="submit_booking">
                  <span :if={@loading} class="loading loading-spinner loading-sm"></span>
                  Confirm Booking
                </button>
              <% else %>
                <button
                  class="btn btn-primary"
                  phx-click="next_step"
                  disabled={!can_proceed?(@step, @booking)}
                >
                  Continue
                </button>
              <% end %>
            </div>
          </div>
        </div>

        <!-- Pricing Summary (shown on later steps) -->
        <div :if={@step in [:schedule, :property, :review] && @pricing} class="card bg-base-100 shadow-xl mt-4">
          <div class="card-body">
            <h3 class="card-title text-lg">Price Summary</h3>
            <div class="space-y-2">
              <div class="flex justify-between">
                <span>Base Price</span>
                <span><%= format_price(@pricing.base_price) %></span>
              </div>
              <div :for={adj <- @pricing.applied_adjustments || []} class="flex justify-between text-sm">
                <span class="text-base-content/70"><%= adj.name %></span>
                <span class={"#{if Decimal.negative?(adj.amount), do: "text-success", else: "text-error"}"}>
                  <%= format_adjustment(adj.amount) %>
                </span>
              </div>
              <div class="divider my-1"></div>
              <div class="flex justify-between font-bold text-lg">
                <span>Total</span>
                <span><%= format_price(@pricing.final_price) %></span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Step Components

  defp services_step(assigns) do
    ~H"""
    <div>
      <h2 class="card-title mb-4">Select Your Services</h2>

      <!-- Territory Selection -->
      <form phx-change="select_territory" class="form-control mb-6">
        <label class="label">
          <span class="label-text font-semibold">Service Area</span>
        </label>
        <select
          class="select select-bordered w-full"
          name="territory_id"
        >
          <option value="" selected={@booking.territory_id == nil}>Choose your area...</option>
          <option :for={territory <- @territories} value={territory.id} selected={@booking.territory_id == territory.id}>
            <%= territory.name %>
          </option>
        </select>
      </form>

      <!-- Product Selection -->
      <div class="form-control">
        <label class="label">
          <span class="label-text font-semibold">Photography Services</span>
        </label>
        <div class="grid gap-4 md:grid-cols-2">
          <div
            :for={product <- @products}
            class={"card bg-base-200 cursor-pointer transition-all hover:shadow-md #{if product.id in @booking.product_ids, do: "ring-2 ring-primary"}"}
            phx-click="toggle_product"
            phx-value-id={product.id}
          >
            <div class="card-body p-4">
              <div class="flex justify-between items-start">
                <div>
                  <h3 class="font-semibold"><%= product.name %></h3>
                  <p class="text-sm text-base-content/70"><%= product.description %></p>
                </div>
                <div class="text-right">
                  <div class="font-bold text-primary"><%= format_price(product.base_price) %></div>
                  <div class="text-xs text-base-content/60"><%= product.duration_minutes %> min</div>
                </div>
              </div>
              <div :if={product.id in @booking.product_ids} class="absolute top-2 right-2">
                <div class="badge badge-primary badge-sm">Selected</div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp add_ons_step(assigns) do
    ~H"""
    <div>
      <h2 class="card-title mb-4">Enhance Your Shoot</h2>
      <p class="text-base-content/70 mb-6">Add extras to get more from your photography session.</p>

      <div class="grid gap-4 md:grid-cols-2">
        <div
          :for={add_on <- @add_ons}
          class={"card bg-base-200 cursor-pointer transition-all hover:shadow-md #{if add_on.id in @booking.add_on_ids, do: "ring-2 ring-primary"}"}
          phx-click="toggle_add_on"
          phx-value-id={add_on.id}
        >
          <div class="card-body p-4">
            <div class="flex justify-between items-start">
              <div>
                <h3 class="font-semibold"><%= add_on.name %></h3>
                <p class="text-sm text-base-content/70"><%= add_on.description %></p>
              </div>
              <div class="font-bold text-primary"><%= format_price(add_on.price) %></div>
            </div>
            <div :if={add_on.id in @booking.add_on_ids} class="absolute top-2 right-2">
              <div class="badge badge-primary badge-sm">Selected</div>
            </div>
          </div>
        </div>
      </div>

      <div :if={Enum.empty?(@add_ons)} class="text-center py-8 text-base-content/60">
        No add-ons available at this time.
      </div>
    </div>
    """
  end

  defp schedule_step(assigns) do
    ~H"""
    <div>
      <h2 class="card-title mb-4">Choose Your Time</h2>

      <!-- Booking Mode Selection -->
      <div class="form-control mb-6">
        <label class="label">
          <span class="label-text font-semibold">Scheduling Flexibility</span>
        </label>
        <div class="grid gap-3 md:grid-cols-2">
          <.booking_mode_card
            mode={:specific_time}
            current={@booking.booking_mode}
            title="Specific Time"
            description="Choose an exact appointment time"
            savings={nil}
          />
          <.booking_mode_card
            mode={:time_of_day}
            current={@booking.booking_mode}
            title="Time of Day"
            description="Morning, afternoon, or evening"
            savings="Save $15"
          />
          <.booking_mode_card
            mode={:anytime}
            current={@booking.booking_mode}
            title="Anytime"
            description="Any time on your selected date"
            savings="Save $25"
          />
          <.booking_mode_card
            mode={:anytime_after_date}
            current={@booking.booking_mode}
            title="Flexible Date"
            description="Any time on or after your date"
            savings="Save $35"
          />
        </div>
      </div>

      <!-- Date Selection -->
      <form phx-change="select_date" class="form-control mb-6">
        <label class="label">
          <span class="label-text font-semibold">Select Date</span>
        </label>
        <input
          type="date"
          class="input input-bordered w-full max-w-xs"
          value={@booking.shoot_date && Date.to_iso8601(@booking.shoot_date)}
          min={Date.to_iso8601(Date.utc_today())}
          name="date"
        />
      </form>

      <!-- Available Slots -->
      <div :if={@booking.shoot_date && @booking.booking_mode == :specific_time} class="form-control">
        <label class="label">
          <span class="label-text font-semibold">Available Times</span>
        </label>

        <div :if={@loading} class="flex justify-center py-8">
          <span class="loading loading-spinner loading-lg"></span>
        </div>

        <div :if={!@loading && Enum.empty?(@available_slots)} class="text-center py-8 text-base-content/60">
          No slots available for this date. Please try another date.
        </div>

        <div :if={!@loading && !Enum.empty?(@available_slots)} class="grid gap-2 md:grid-cols-4">
          <button
            :for={{slot, index} <- Enum.with_index(@available_slots)}
            class={"btn #{if slot_selected?(@booking.selected_slot, slot), do: "btn-primary", else: "btn-ghost"}"}
            phx-click="select_slot"
            phx-value-index={index}
          >
            <%= format_time(slot.start_time) %>
          </button>
        </div>
      </div>

      <div :if={@booking.shoot_date && @booking.booking_mode != :specific_time} class="alert alert-info">
        <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" class="h-6 w-6 shrink-0 stroke-current">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path>
        </svg>
        <span>With flexible scheduling, we'll confirm your exact time within 24 hours of booking.</span>
      </div>
    </div>
    """
  end

  defp booking_mode_card(assigns) do
    ~H"""
    <div
      class={"card bg-base-200 cursor-pointer transition-all hover:shadow-md #{if @mode == @current, do: "ring-2 ring-primary"}"}
      phx-click="select_booking_mode"
      phx-value-mode={@mode}
    >
      <div class="card-body p-4">
        <div class="flex justify-between items-start">
          <div>
            <h4 class="font-semibold"><%= @title %></h4>
            <p class="text-sm text-base-content/70"><%= @description %></p>
          </div>
          <div :if={@savings} class="badge badge-success"><%= @savings %></div>
        </div>
      </div>
    </div>
    """
  end

  defp property_step(assigns) do
    ~H"""
    <div>
      <h2 class="card-title mb-4">Property Details</h2>

      <form phx-change="update_property" class="space-y-4">
        <div class="form-control">
          <label class="label">
            <span class="label-text">Property Address</span>
          </label>
          <input
            type="text"
            class="input input-bordered w-full"
            placeholder="123 Main Street"
            value={@booking.property_address}
            phx-debounce="300"
            name="property_address"
          />
        </div>

        <div class="grid gap-4 md:grid-cols-3">
          <div class="form-control">
            <label class="label">
              <span class="label-text">City</span>
            </label>
            <input
              type="text"
              class="input input-bordered w-full"
              value={@booking.property_city}
              phx-debounce="300"
              name="property_city"
            />
          </div>
          <div class="form-control">
            <label class="label">
              <span class="label-text">State</span>
            </label>
            <input
              type="text"
              class="input input-bordered w-full"
              maxlength="2"
              value={@booking.property_state}
              phx-debounce="300"
              name="property_state"
            />
          </div>
          <div class="form-control">
            <label class="label">
              <span class="label-text">ZIP Code</span>
            </label>
            <input
              type="text"
              class="input input-bordered w-full"
              maxlength="10"
              value={@booking.property_zip}
              phx-debounce="300"
              name="property_zip"
            />
          </div>
        </div>

        <div class="form-control">
          <label class="label">
            <span class="label-text">Special Instructions (optional)</span>
          </label>
          <textarea
            class="textarea textarea-bordered w-full"
            rows="3"
            placeholder="Gate codes, parking instructions, etc."
            phx-debounce="300"
            name="special_instructions"
          ><%= @booking.special_instructions %></textarea>
        </div>

        <div class="divider">Contact Information</div>

        <div class="grid gap-4 md:grid-cols-2">
          <div class="form-control">
            <label class="label">
              <span class="label-text">Contact Name</span>
            </label>
            <input
              type="text"
              class="input input-bordered w-full"
              value={@booking.contact_name}
              phx-debounce="300"
              name="contact_name"
            />
          </div>
          <div class="form-control">
            <label class="label">
              <span class="label-text">Contact Phone</span>
            </label>
            <input
              type="tel"
              class="input input-bordered w-full"
              value={@booking.contact_phone}
              phx-debounce="300"
              name="contact_phone"
            />
          </div>
        </div>

        <div class="form-control">
          <label class="label">
            <span class="label-text">Contact Email</span>
          </label>
          <input
            type="email"
            class="input input-bordered w-full"
            value={@booking.contact_email}
            phx-debounce="300"
            name="contact_email"
          />
        </div>
      </form>
    </div>
    """
  end

  defp review_step(assigns) do
    selected_products = Enum.filter(assigns.products, &(&1.id in assigns.booking.product_ids))
    selected_add_ons = Enum.filter(assigns.add_ons, &(&1.id in assigns.booking.add_on_ids))
    territory = Enum.find(assigns.territories, &(&1.id == assigns.booking.territory_id))

    assigns =
      assigns
      |> assign(:selected_products, selected_products)
      |> assign(:selected_add_ons, selected_add_ons)
      |> assign(:territory, territory)

    ~H"""
    <div>
      <h2 class="card-title mb-4">Review Your Booking</h2>

      <div class="space-y-6">
        <!-- Services -->
        <div>
          <h3 class="font-semibold text-lg mb-2">Services</h3>
          <div class="bg-base-200 rounded-lg p-4">
            <div :for={product <- @selected_products} class="flex justify-between mb-2">
              <span><%= product.name %></span>
              <span class="font-semibold"><%= format_price(product.base_price) %></span>
            </div>
            <div :for={add_on <- @selected_add_ons} class="flex justify-between text-sm">
              <span class="text-base-content/70">+ <%= add_on.name %></span>
              <span><%= format_price(add_on.price) %></span>
            </div>
          </div>
        </div>

        <!-- Schedule -->
        <div>
          <h3 class="font-semibold text-lg mb-2">Schedule</h3>
          <div class="bg-base-200 rounded-lg p-4">
            <div class="flex justify-between mb-2">
              <span>Date</span>
              <span class="font-semibold"><%= format_date(@booking.shoot_date) %></span>
            </div>
            <div class="flex justify-between mb-2">
              <span>Booking Type</span>
              <span><%= format_booking_mode(@booking.booking_mode) %></span>
            </div>
            <div :if={@booking.selected_slot} class="flex justify-between">
              <span>Time</span>
              <span class="font-semibold"><%= format_time(@booking.selected_slot.start_time) %></span>
            </div>
          </div>
        </div>

        <!-- Property -->
        <div>
          <h3 class="font-semibold text-lg mb-2">Property</h3>
          <div class="bg-base-200 rounded-lg p-4">
            <p><%= @booking.property_address %></p>
            <p><%= @booking.property_city %>, <%= @booking.property_state %> <%= @booking.property_zip %></p>
            <p :if={@territory} class="text-sm text-base-content/70 mt-2">
              Service Area: <%= @territory.name %>
            </p>
          </div>
        </div>

        <!-- Contact -->
        <div>
          <h3 class="font-semibold text-lg mb-2">Contact</h3>
          <div class="bg-base-200 rounded-lg p-4">
            <p><%= @booking.contact_name %></p>
            <p class="text-sm text-base-content/70"><%= @booking.contact_phone %></p>
            <p class="text-sm text-base-content/70"><%= @booking.contact_email %></p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Event Handlers

  @impl true
  def handle_event("select_territory", %{"territory_id" => territory_id}, socket) do
    territory_id = if territory_id == "", do: nil, else: territory_id
    booking = Map.put(socket.assigns.booking, :territory_id, territory_id)
    {:noreply, assign(socket, :booking, booking)}
  end

  @impl true
  def handle_event("toggle_product", %{"id" => product_id}, socket) do
    product_ids = socket.assigns.booking.product_ids

    new_product_ids =
      if product_id in product_ids do
        List.delete(product_ids, product_id)
      else
        [product_id | product_ids]
      end

    booking = Map.put(socket.assigns.booking, :product_ids, new_product_ids)
    socket = assign(socket, :booking, booking)
    socket = maybe_update_pricing(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_add_on", %{"id" => add_on_id}, socket) do
    add_on_ids = socket.assigns.booking.add_on_ids

    new_add_on_ids =
      if add_on_id in add_on_ids do
        List.delete(add_on_ids, add_on_id)
      else
        [add_on_id | add_on_ids]
      end

    booking = Map.put(socket.assigns.booking, :add_on_ids, new_add_on_ids)
    socket = assign(socket, :booking, booking)
    socket = maybe_update_pricing(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_event("select_booking_mode", %{"mode" => mode}, socket) do
    mode = String.to_existing_atom(mode)
    booking = Map.put(socket.assigns.booking, :booking_mode, mode)
    socket = assign(socket, :booking, booking)
    socket = maybe_update_pricing(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_event("select_date", %{"date" => date_str}, socket) do
    case Date.from_iso8601(date_str) do
      {:ok, date} ->
        booking = Map.put(socket.assigns.booking, :shoot_date, date)
        socket = assign(socket, :booking, booking)
        socket = maybe_load_slots(socket)
        {:noreply, socket}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("select_slot", %{"index" => index_str}, socket) do
    index = String.to_integer(index_str)
    slot = Enum.at(socket.assigns.available_slots, index)
    booking = Map.put(socket.assigns.booking, :selected_slot, slot)
    {:noreply, assign(socket, :booking, booking)}
  end

  @impl true
  def handle_event("update_property", params, socket) do
    booking =
      socket.assigns.booking
      |> maybe_update_field(:property_address, params["property_address"])
      |> maybe_update_field(:property_city, params["property_city"])
      |> maybe_update_field(:property_state, params["property_state"])
      |> maybe_update_field(:property_zip, params["property_zip"])
      |> maybe_update_field(:special_instructions, params["special_instructions"])
      |> maybe_update_field(:contact_name, params["contact_name"])
      |> maybe_update_field(:contact_phone, params["contact_phone"])
      |> maybe_update_field(:contact_email, params["contact_email"])

    {:noreply, assign(socket, :booking, booking)}
  end

  @impl true
  def handle_event("next_step", _params, socket) do
    current_index = Enum.find_index(@steps, &(&1 == socket.assigns.step))
    next_step = Enum.at(@steps, current_index + 1)

    socket =
      socket
      |> assign(:step, next_step)
      |> assign(:error, nil)
      |> maybe_load_slots()
      |> maybe_update_pricing()

    {:noreply, socket}
  end

  @impl true
  def handle_event("prev_step", _params, socket) do
    current_index = Enum.find_index(@steps, &(&1 == socket.assigns.step))
    prev_step = Enum.at(@steps, current_index - 1)
    {:noreply, assign(socket, :step, prev_step)}
  end

  @impl true
  def handle_event("submit_booking", _params, socket) do
    # TODO: Create order and shoot records
    # For now, just show success
    {:noreply,
     socket
     |> put_flash(:info, "Booking submitted successfully!")
     |> push_navigate(to: ~p"/")}
  end

  # Private functions

  defp maybe_update_field(booking, _key, nil), do: booking
  defp maybe_update_field(booking, key, value), do: Map.put(booking, key, value)

  defp maybe_load_slots(socket) do
    booking = socket.assigns.booking

    if booking.territory_id && booking.shoot_date && booking.booking_mode == :specific_time do
      duration = calculate_duration(booking, socket.assigns.products)

      params = %{
        date: booking.shoot_date,
        territory_id: booking.territory_id,
        duration_minutes: duration,
        booking_mode: booking.booking_mode
      }

      socket = assign(socket, :loading, true)

      case SlotFinder.find_slots(params) do
        {:ok, result} ->
          socket
          |> assign(:available_slots, result.slots)
          |> assign(:loading, false)
          |> assign(:error, nil)

        {:error, reason} ->
          socket
          |> assign(:available_slots, [])
          |> assign(:loading, false)
          |> assign(:error, format_error(reason))
      end
    else
      socket
    end
  end

  defp maybe_update_pricing(socket) do
    booking = socket.assigns.booking

    if Enum.any?(booking.product_ids) do
      params = %{
        product_ids: booking.product_ids,
        add_on_ids: booking.add_on_ids,
        territory_id: booking.territory_id,
        booking_mode: booking.booking_mode,
        shoot_date: booking.shoot_date
      }

      case PriceCalculator.calculate(params) do
        {:ok, pricing} ->
          assign(socket, :pricing, pricing)

        {:error, _} ->
          socket
      end
    else
      assign(socket, :pricing, nil)
    end
  end

  defp calculate_duration(booking, products) do
    selected = Enum.filter(products, &(&1.id in booking.product_ids))

    Enum.reduce(selected, 0, fn product, acc ->
      acc + (product.duration_minutes || 0)
    end)
  end

  defp step_completed?(current_step, step, steps) do
    current_index = Enum.find_index(steps, &(&1 == current_step))
    step_index = Enum.find_index(steps, &(&1 == step))
    step_index <= current_index
  end

  defp step_label(:services), do: "Services"
  defp step_label(:add_ons), do: "Add-ons"
  defp step_label(:schedule), do: "Schedule"
  defp step_label(:property), do: "Property"
  defp step_label(:review), do: "Review"

  defp can_proceed?(:services, booking) do
    booking.territory_id != nil && Enum.any?(booking.product_ids)
  end

  defp can_proceed?(:add_ons, _booking), do: true

  defp can_proceed?(:schedule, booking) do
    booking.shoot_date != nil &&
      (booking.booking_mode != :specific_time || booking.selected_slot != nil)
  end

  defp can_proceed?(:property, booking) do
    booking.property_address != "" &&
      booking.property_city != "" &&
      booking.contact_name != "" &&
      booking.contact_email != ""
  end

  defp can_proceed?(:review, _booking), do: true

  defp slot_selected?(nil, _slot), do: false
  defp slot_selected?(selected, slot) do
    selected.start_time == slot.start_time &&
      selected.date == slot.date &&
      selected.photographer_id == slot.photographer_id
  end

  defp format_price(nil), do: "$0.00"
  defp format_price(price) when is_binary(price), do: "$#{price}"
  defp format_price(%Decimal{} = price), do: "$#{Decimal.round(price, 2)}"

  defp format_adjustment(%Decimal{} = amount) do
    if Decimal.negative?(amount) do
      "-$#{Decimal.abs(amount) |> Decimal.round(2)}"
    else
      "+$#{Decimal.round(amount, 2)}"
    end
  end

  defp format_time(nil), do: ""
  defp format_time(%Time{} = time), do: Calendar.strftime(time, "%I:%M %p")

  defp format_date(nil), do: "Not selected"
  defp format_date(%Date{} = date), do: Calendar.strftime(date, "%B %d, %Y")

  defp format_booking_mode(:specific_time), do: "Specific Time"
  defp format_booking_mode(:time_of_day), do: "Time of Day"
  defp format_booking_mode(:anytime), do: "Anytime"
  defp format_booking_mode(:anytime_after_date), do: "Flexible Date"

  defp format_error(:territory_not_found), do: "Service area not found"
  defp format_error(:no_photographers_available), do: "No photographers available in this area"
  defp format_error(:invalid_product), do: "One or more selected products are unavailable"
  defp format_error(reason), do: "An error occurred: #{inspect(reason)}"
end
