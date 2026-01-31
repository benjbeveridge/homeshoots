defmodule HomeShootsWeb.Admin.PricingLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.Pricing
  alias HomeShoots.Pricing.{PricingPolicy, PricingAdjustment}
  alias HomeShoots.Catalog
  alias HomeShoots.Scheduling

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Pricing")
     |> assign(:scope, socket.assigns.current_scope)
     |> load_data()
     |> reset_modal_state()}
  end

  defp reset_modal_state(socket) do
    assign(socket,
      show_policy_modal: false,
      show_adjustment_modal: false,
      show_delete_modal: false,
      editing_policy: nil,
      editing_adjustment: nil,
      delete_target: nil,
      policy_form: nil,
      adjustment_form: nil
    )
  end

  defp load_data(socket) do
    scope = socket.assigns.scope
    policies = Pricing.list_pricing_policies(scope)
    adjustments = Pricing.list_pricing_adjustments(scope)
    products = Catalog.list_products(scope)
    territories = Scheduling.list_territories(scope)

    socket
    |> assign(:policies, policies)
    |> assign(:adjustments, adjustments)
    |> assign(:products, products)
    |> assign(:territories, territories)
  end

  @impl true
  def handle_params(_params, _uri, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.admin flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="space-y-8">
        <!-- Pricing Policies Section -->
        <div class="space-y-4">
          <div class="flex justify-between items-center">
            <div>
              <h2 class="text-xl font-bold">Pricing Policies</h2>
              <p class="text-sm text-base-content/60">Base pricing rules for products and territories</p>
            </div>
            <button phx-click="new_policy" class="btn btn-primary btn-sm gap-2">
              <.icon name="hero-plus" class="size-4" /> Add Policy
            </button>
          </div>

          <div class="card bg-base-100 shadow-lg overflow-hidden">
            <div class="overflow-x-auto">
              <table class="table">
                <thead class="bg-base-200/50">
                  <tr>
                    <th>Name</th>
                    <th>Base Price</th>
                    <th>Product</th>
                    <th>Territory</th>
                    <th>Effective Period</th>
                    <th>Priority</th>
                    <th>Status</th>
                    <th class="text-right">Actions</th>
                  </tr>
                </thead>
                <tbody>
                  <%= if Enum.empty?(@policies) do %>
                    <tr>
                      <td colspan="8" class="text-center py-12">
                        <div class="flex flex-col items-center gap-2">
                          <.icon name="hero-currency-dollar" class="size-12 text-base-content/20" />
                          <p class="text-base-content/60">No pricing policies defined</p>
                          <button phx-click="new_policy" class="btn btn-primary btn-sm mt-2">
                            Create your first policy
                          </button>
                        </div>
                      </td>
                    </tr>
                  <% else %>
                    <%= for policy <- @policies do %>
                      <tr class="hover">
                        <td class="font-medium">{policy.name}</td>
                        <td>
                          <%= if policy.base_price do %>
                            <span class="font-mono">${Decimal.to_string(policy.base_price)}</span>
                          <% else %>
                            <span class="text-base-content/40">—</span>
                          <% end %>
                        </td>
                        <td>
                          <%= if policy.product_id do %>
                            <span class="badge badge-ghost badge-sm">{get_product_name(@products, policy.product_id)}</span>
                          <% else %>
                            <span class="text-base-content/40">All</span>
                          <% end %>
                        </td>
                        <td>
                          <%= if policy.territory_id do %>
                            <span class="badge badge-ghost badge-sm">{get_territory_name(@territories, policy.territory_id)}</span>
                          <% else %>
                            <span class="text-base-content/40">All</span>
                          <% end %>
                        </td>
                        <td class="text-sm">
                          <div class="flex items-center gap-1">
                            <span>{format_date(policy.effective_from)}</span>
                            <.icon name="hero-arrow-right" class="size-3" />
                            <span>{format_date(policy.effective_to) || "∞"}</span>
                          </div>
                        </td>
                        <td>
                          <span class="badge badge-neutral badge-sm">{policy.priority}</span>
                        </td>
                        <td>
                          <span class={"badge badge-sm #{if policy.active, do: "badge-success", else: "badge-error"}"}>
                            {if policy.active, do: "Active", else: "Inactive"}
                          </span>
                        </td>
                        <td class="text-right">
                          <div class="join">
                            <button phx-click="edit_policy" phx-value-id={policy.id} class="btn btn-ghost btn-xs join-item">
                              <.icon name="hero-pencil" class="size-4" />
                            </button>
                            <button phx-click="delete_policy" phx-value-id={policy.id} class="btn btn-ghost btn-xs join-item text-error">
                              <.icon name="hero-trash" class="size-4" />
                            </button>
                          </div>
                        </td>
                      </tr>
                    <% end %>
                  <% end %>
                </tbody>
              </table>
            </div>
          </div>
        </div>

        <!-- Pricing Adjustments Section -->
        <div class="space-y-4">
          <div class="flex justify-between items-center">
            <div>
              <h2 class="text-xl font-bold">Pricing Adjustments</h2>
              <p class="text-sm text-base-content/60">Dynamic modifiers applied based on conditions</p>
            </div>
            <div class="flex gap-2">
              <button phx-click="new_waiver" class="btn btn-warning btn-sm gap-2">
                <.icon name="hero-receipt-percent" class="size-4" /> Add Fee Waiver
              </button>
              <button phx-click="new_adjustment" class="btn btn-secondary btn-sm gap-2">
                <.icon name="hero-plus" class="size-4" /> Add Adjustment
              </button>
            </div>
          </div>

          <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
            <%= for {type, type_adjustments} <- group_adjustments(@adjustments) do %>
              <.adjustment_group
                type={type}
                adjustments={type_adjustments}
                on_edit="edit_adjustment"
                on_delete="delete_adjustment"
              />
            <% end %>
          </div>

          <%= if Enum.empty?(@adjustments) do %>
            <div class="card bg-base-100 shadow">
              <div class="card-body items-center text-center py-12">
                <.icon name="hero-adjustments-horizontal" class="size-12 text-base-content/20" />
                <p class="text-base-content/60">No pricing adjustments configured</p>
                <button phx-click="new_adjustment" class="btn btn-secondary btn-sm mt-2">
                  Create your first adjustment
                </button>
              </div>
            </div>
          <% end %>
        </div>
      </div>

      <!-- Policy Modal -->
      <.modal :if={@show_policy_modal} id="policy-modal" show on_cancel={JS.push("close_policy_modal")}>
        <.policy_form
          form={@policy_form}
          editing={@editing_policy}
          products={@products}
          territories={@territories}
        />
      </.modal>

      <!-- Adjustment Modal -->
      <.modal :if={@show_adjustment_modal} id="adjustment-modal" show on_cancel={JS.push("close_adjustment_modal")}>
        <.adjustment_form
          form={@adjustment_form}
          editing={@editing_adjustment}
        />
      </.modal>

      <!-- Delete Confirmation Modal -->
      <.modal :if={@show_delete_modal} id="delete-modal" show on_cancel={JS.push("close_delete_modal")}>
        <div class="text-center py-4">
          <.icon name="hero-exclamation-triangle" class="size-16 text-error mx-auto mb-4" />
          <h3 class="text-lg font-bold mb-2">Confirm Deletion</h3>
          <p class="text-base-content/70 mb-6">
            Are you sure you want to delete this {delete_type(@delete_target)}?
            This action cannot be undone.
          </p>
          <div class="flex justify-center gap-3">
            <button phx-click="close_delete_modal" class="btn btn-ghost">
              Cancel
            </button>
            <button phx-click="confirm_delete" class="btn btn-error">
              Delete
            </button>
          </div>
        </div>
      </.modal>
    </Layouts.admin>
    """
  end

  # Policy Form Component
  defp policy_form(assigns) do
    ~H"""
    <div>
      <h3 class="text-lg font-bold mb-4">
        {if @editing, do: "Edit Policy", else: "New Pricing Policy"}
      </h3>

      <.form for={@form} phx-submit="save_policy" class="space-y-4">
        <.input field={@form[:name]} type="text" label="Policy Name" placeholder="e.g., Standard Pricing" required />

        <div class="grid grid-cols-2 gap-4">
          <.input field={@form[:base_price]} type="number" label="Base Price ($)" step="0.01" min="0" placeholder="0.00" />
          <.input field={@form[:priority]} type="number" label="Priority" value={@form[:priority].value || 0} />
        </div>

        <div class="grid grid-cols-2 gap-4">
          <div>
            <label class="label"><span class="label-text">Product (optional)</span></label>
            <select name={@form[:product_id].name} class="select select-bordered w-full">
              <option value="">All Products</option>
              <%= for product <- @products do %>
                <option value={product.id} selected={to_string(@form[:product_id].value) == to_string(product.id)}>
                  {product.name}
                </option>
              <% end %>
            </select>
          </div>
          <div>
            <label class="label"><span class="label-text">Territory (optional)</span></label>
            <select name={@form[:territory_id].name} class="select select-bordered w-full">
              <option value="">All Territories</option>
              <%= for territory <- @territories do %>
                <option value={territory.id} selected={to_string(@form[:territory_id].value) == to_string(territory.id)}>
                  {territory.name}
                </option>
              <% end %>
            </select>
          </div>
        </div>

        <div class="grid grid-cols-2 gap-4">
          <.input field={@form[:effective_from]} type="date" label="Effective From" required />
          <.input field={@form[:effective_to]} type="date" label="Effective To (optional)" />
        </div>

        <div class="form-control">
          <label class="label cursor-pointer justify-start gap-3">
            <input type="checkbox" name={@form[:active].name} value="true" checked={@form[:active].value != false} class="checkbox checkbox-primary" />
            <span class="label-text">Active</span>
          </label>
        </div>

        <div class="flex justify-end gap-3 pt-4 border-t">
          <button type="button" phx-click="close_policy_modal" class="btn btn-ghost">Cancel</button>
          <button type="submit" class="btn btn-primary">
            {if @editing, do: "Update Policy", else: "Create Policy"}
          </button>
        </div>
      </.form>
    </div>
    """
  end

  defp adjustment_form(assigns) do
    assigns =
      assigns
      |> assign(:adjustment_types, PricingAdjustment.adjustment_type_options())
      |> assign(:modifier_types, PricingAdjustment.modifier_type_options())

    ~H"""
    <div>
      <h3 class="text-lg font-bold mb-4">
        {if @editing, do: "Edit Adjustment", else: "New Pricing Adjustment"}
      </h3>

      <.form for={@form} phx-submit="save_adjustment" phx-change="validate_adjustment" class="space-y-4">
        <.input field={@form[:name]} type="text" label="Adjustment Name" placeholder="e.g., Same-day booking fee" required />

        <div class="grid grid-cols-2 gap-4">
          <div>
            <label class="label"><span class="label-text">Type</span></label>
            <select name={@form[:adjustment_type].name} class="select select-bordered w-full" required>
              <option value="">Select type...</option>
              <%= for {label, value} <- @adjustment_types do %>
                <option value={value} selected={to_string(@form[:adjustment_type].value) == value}>
                  {label}
                </option>
              <% end %>
            </select>
          </div>
          <.input field={@form[:priority]} type="number" label="Priority" value={@form[:priority].value || 0} />
        </div>

        <div class="grid grid-cols-2 gap-4">
          <div>
            <label class="label"><span class="label-text">Modifier Type</span></label>
            <select name={@form[:modifier_type].name} class="select select-bordered w-full" required>
              <%= for {label, value} <- @modifier_types do %>
                <option value={value} selected={to_string(@form[:modifier_type].value) == value}>
                  {label}
                </option>
              <% end %>
            </select>
          </div>
          <.input
            field={@form[:modifier_value]}
            type="number"
            label="Modifier Value"
            step="0.01"
            placeholder={if @form[:modifier_type].value == "percentage", do: "e.g., -10 for 10% off", else: "e.g., -25 for $25 off"}
            required
          />
        </div>

        <div class="grid grid-cols-2 gap-4">
          <.input field={@form[:min_amount]} type="number" label="Min Amount (optional)" step="0.01" />
          <.input field={@form[:max_amount]} type="number" label="Max Amount (optional)" step="0.01" />
        </div>

        <.input field={@form[:description]} type="textarea" label="Description (shown to customers)" rows="2" placeholder="Brief explanation of this adjustment..." />

        <.input field={@form[:internal_notes]} type="textarea" label="Internal Notes (staff only)" rows="2" placeholder="Internal notes about when/why to apply..." />

        <div class="bg-base-200 rounded-lg p-4">
          <label class="label"><span class="label-text font-medium">Conditions (JSON)</span></label>
          <p class="text-xs text-base-content/60 mb-2">
            Define when this adjustment applies. See placeholder for example format.
          </p>
          <textarea
            name={@form[:conditions].name}
            class="textarea textarea-bordered w-full font-mono text-sm"
            rows="3"
            placeholder='{"min_days": 0, "max_days": 1}'
          >{format_conditions(@form[:conditions].value)}</textarea>
        </div>

        <div class="flex gap-4">
          <label class="label cursor-pointer justify-start gap-3">
            <input type="checkbox" name={@form[:stackable].name} value="true" checked={@form[:stackable].value != false} class="checkbox checkbox-secondary" />
            <span class="label-text">Stackable with other adjustments</span>
          </label>
          <label class="label cursor-pointer justify-start gap-3">
            <input type="checkbox" name={@form[:active].name} value="true" checked={@form[:active].value != false} class="checkbox checkbox-primary" />
            <span class="label-text">Active</span>
          </label>
        </div>

        <div class="flex justify-end gap-3 pt-4 border-t">
          <button type="button" phx-click="close_adjustment_modal" class="btn btn-ghost">Cancel</button>
          <button type="submit" class="btn btn-secondary">
            {if @editing, do: "Update Adjustment", else: "Create Adjustment"}
          </button>
        </div>
      </.form>
    </div>
    """
  end

  defp adjustment_group(assigns) do
    assigns = assign(assigns, :config, PricingAdjustment.get_type_config(assigns.type))

    ~H"""
    <div class="card bg-base-100 shadow">
      <div class="card-body">
        <div class="flex items-center gap-2 mb-3">
          <div class={"badge badge-#{@config.color} gap-1"}>
            <.icon name={@config.icon} class="size-4" />
            {@config.label}
          </div>
          <span class="text-sm text-base-content/60">({length(@adjustments)})</span>
        </div>
        <div class="space-y-2">
          <%= for adj <- @adjustments do %>
            <div class="flex items-center justify-between p-3 bg-base-200 rounded-lg group">
              <div class="flex-1">
                <div class="flex items-center gap-2">
                  <span class="font-medium text-sm">{adj.name}</span>
                  <%= if !adj.active do %>
                    <span class="badge badge-error badge-xs">Inactive</span>
                  <% end %>
                  <%= if !adj.stackable do %>
                    <span class="badge badge-warning badge-xs">Non-stackable</span>
                  <% end %>
                </div>
                <%= if adj.description do %>
                  <p class="text-xs text-base-content/60 mt-1">{adj.description}</p>
                <% end %>
              </div>
              <div class="flex items-center gap-3">
                <div class="text-right">
                  <span class={"font-bold #{modifier_color(adj.modifier_value)}"}>
                    {format_modifier(adj.modifier_value, adj.modifier_type)}
                  </span>
                </div>
                <div class="opacity-0 group-hover:opacity-100 transition-opacity">
                  <div class="join">
                    <button phx-click={@on_edit} phx-value-id={adj.id} class="btn btn-ghost btn-xs join-item">
                      <.icon name="hero-pencil" class="size-3" />
                    </button>
                    <button phx-click={@on_delete} phx-value-id={adj.id} class="btn btn-ghost btn-xs join-item text-error">
                      <.icon name="hero-trash" class="size-3" />
                    </button>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Event Handlers

  @impl true
  def handle_event("new_policy", _params, socket) do
    changeset =
      Pricing.change_pricing_policy(%PricingPolicy{
        effective_from: Date.utc_today(),
        active: true
      })

    {:noreply,
     socket
     |> assign(:show_policy_modal, true)
     |> assign(:editing_policy, nil)
     |> assign(:policy_form, to_form(changeset))}
  end

  def handle_event("edit_policy", %{"id" => id}, socket) do
    policy = Pricing.get_pricing_policy!(socket.assigns.scope, id)
    changeset = Pricing.change_pricing_policy(policy)

    {:noreply,
     socket
     |> assign(:show_policy_modal, true)
     |> assign(:editing_policy, policy)
     |> assign(:policy_form, to_form(changeset))}
  end

  def handle_event("close_policy_modal", _params, socket) do
    {:noreply, close_policy_modal(socket)}
  end

  def handle_event("save_policy", %{"pricing_policy" => params}, socket) do
    params = normalize_policy_params(params)
    editing = socket.assigns.editing_policy

    result =
      if editing do
        Pricing.update_pricing_policy(editing, params)
      else
        Pricing.create_pricing_policy(socket.assigns.scope, params)
      end

    case result do
      {:ok, _policy} ->
        message = if editing, do: "Policy updated", else: "Policy created"

        {:noreply,
         socket
         |> put_flash(:info, message)
         |> close_policy_modal()
         |> load_data()}

      {:error, changeset} ->
        {:noreply, assign(socket, :policy_form, to_form(changeset))}
    end
  end

  def handle_event("new_adjustment", _params, socket) do
    {:noreply, open_adjustment_modal(socket, nil)}
  end

  def handle_event("new_waiver", _params, socket) do
    {:noreply, open_adjustment_modal(socket, "manual_waiver")}
  end

  def handle_event("edit_adjustment", %{"id" => id}, socket) do
    adjustment = Pricing.get_pricing_adjustment!(socket.assigns.scope, id)
    changeset = Pricing.change_pricing_adjustment(adjustment)

    {:noreply,
     socket
     |> assign(:show_adjustment_modal, true)
     |> assign(:editing_adjustment, adjustment)
     |> assign(:adjustment_form, to_form(changeset))}
  end

  def handle_event("close_adjustment_modal", _params, socket) do
    {:noreply, close_adjustment_modal(socket)}
  end

  def handle_event("validate_adjustment", %{"pricing_adjustment" => params}, socket) do
    params = normalize_adjustment_params(params)

    adjustment = socket.assigns.editing_adjustment || %PricingAdjustment{}

    changeset =
      adjustment
      |> Pricing.change_pricing_adjustment(params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :adjustment_form, to_form(changeset))}
  end

  def handle_event("save_adjustment", %{"pricing_adjustment" => params}, socket) do
    params = normalize_adjustment_params(params)
    editing = socket.assigns.editing_adjustment

    result =
      if editing do
        Pricing.update_pricing_adjustment(editing, params)
      else
        Pricing.create_pricing_adjustment(socket.assigns.scope, params)
      end

    case result do
      {:ok, _adjustment} ->
        message = if editing, do: "Adjustment updated", else: "Adjustment created"

        {:noreply,
         socket
         |> put_flash(:info, message)
         |> close_adjustment_modal()
         |> load_data()}

      {:error, changeset} ->
        {:noreply, assign(socket, :adjustment_form, to_form(changeset))}
    end
  end

  def handle_event("delete_policy", %{"id" => id}, socket) do
    policy = Pricing.get_pricing_policy!(socket.assigns.scope, id)

    {:noreply,
     socket
     |> assign(:show_delete_modal, true)
     |> assign(:delete_target, {:policy, policy})}
  end

  def handle_event("delete_adjustment", %{"id" => id}, socket) do
    adjustment = Pricing.get_pricing_adjustment!(socket.assigns.scope, id)

    {:noreply,
     socket
     |> assign(:show_delete_modal, true)
     |> assign(:delete_target, {:adjustment, adjustment})}
  end

  def handle_event("close_delete_modal", _params, socket) do
    {:noreply, close_delete_modal(socket)}
  end

  def handle_event("confirm_delete", _params, socket) do
    result =
      case socket.assigns.delete_target do
        {:policy, policy} -> Pricing.delete_pricing_policy(policy)
        {:adjustment, adjustment} -> Pricing.delete_pricing_adjustment(adjustment)
        nil -> {:error, :no_target}
      end

    socket = close_delete_modal(socket)

    case result do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Deleted successfully") |> load_data()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to delete")}
    end
  end

  # Modal State Helpers

  defp close_policy_modal(socket) do
    assign(socket, show_policy_modal: false, editing_policy: nil, policy_form: nil)
  end

  defp open_adjustment_modal(socket, adjustment_type) do
    adjustment = %PricingAdjustment{
      adjustment_type: adjustment_type,
      modifier_type: "flat",
      conditions: %{},
      stackable: true,
      active: true
    }

    changeset = Pricing.change_pricing_adjustment(adjustment)

    assign(socket,
      show_adjustment_modal: true,
      editing_adjustment: nil,
      adjustment_form: to_form(changeset)
    )
  end

  defp close_adjustment_modal(socket) do
    assign(socket, show_adjustment_modal: false, editing_adjustment: nil, adjustment_form: nil)
  end

  defp close_delete_modal(socket) do
    assign(socket, show_delete_modal: false, delete_target: nil)
  end

  # Helper Functions

  defp normalize_policy_params(params) do
    params
    |> Map.update("product_id", nil, &empty_to_nil/1)
    |> Map.update("territory_id", nil, &empty_to_nil/1)
    |> Map.update("effective_to", nil, &empty_to_nil/1)
    |> Map.update("base_price", nil, &empty_to_nil/1)
    |> Map.put("active", params["active"] == "true")
  end

  defp normalize_adjustment_params(params) do
    conditions =
      case params["conditions"] do
        "" -> %{}
        nil -> %{}
        json when is_binary(json) ->
          case Jason.decode(json) do
            {:ok, map} -> map
            _ -> %{}
          end
        map when is_map(map) -> map
      end

    params
    |> Map.put("conditions", conditions)
    |> Map.update("min_amount", nil, &empty_to_nil/1)
    |> Map.update("max_amount", nil, &empty_to_nil/1)
    |> Map.put("active", params["active"] == "true")
    |> Map.put("stackable", params["stackable"] == "true")
  end

  defp empty_to_nil(""), do: nil
  defp empty_to_nil(val), do: val

  defp format_conditions(nil), do: ""
  defp format_conditions(%{} = map) when map == %{}, do: ""
  defp format_conditions(%{} = map), do: Jason.encode!(map, pretty: true)
  defp format_conditions(val) when is_binary(val), do: val

  defp group_adjustments(adjustments) do
    adjustments
    |> Enum.group_by(& &1.adjustment_type)
    |> Enum.sort_by(fn {type, _} -> PricingAdjustment.get_type_config(type).order end)
  end

  defp format_modifier(value, "flat") do
    sign = if Decimal.negative?(value), do: "", else: "+"
    "#{sign}$#{Decimal.abs(value)}"
  end

  defp format_modifier(value, "percentage") do
    sign = if Decimal.negative?(value), do: "", else: "+"
    "#{sign}#{Decimal.abs(value)}%"
  end

  defp format_modifier(value, _), do: Decimal.to_string(value)

  defp modifier_color(value) do
    if Decimal.negative?(value), do: "text-success", else: "text-error"
  end

  defp format_date(nil), do: nil
  defp format_date(%Date{} = date), do: Calendar.strftime(date, "%b %d, %Y")

  defp get_product_name(products, id), do: find_name(products, id)

  defp get_territory_name(territories, id), do: find_name(territories, id)

  defp find_name(items, id) do
    case Enum.find(items, &(&1.id == id)) do
      nil -> "Unknown"
      item -> item.name
    end
  end

  defp delete_type({:policy, _}), do: "pricing policy"
  defp delete_type({:adjustment, _}), do: "pricing adjustment"
  defp delete_type(_), do: "item"
end
