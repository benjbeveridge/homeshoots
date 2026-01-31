defmodule HomeShootsWeb.Admin.TerritoriesLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.Scheduling
  alias HomeShoots.Scheduling.Territory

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
    |> assign(:page_title, "Territories")
    |> assign(:territory, nil)
    |> assign(:form, nil)
  end

  defp apply_action(socket, :new, _params) do
    territory = %Territory{
      timezone: "America/Denver",
      minimum_notice_hours: 24,
      active: true
    }
    changeset = Scheduling.change_territory(territory)

    socket
    |> assign(:page_title, "New Territory")
    |> assign(:territory, territory)
    |> assign(:form, to_form(changeset))
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    scope = socket.assigns.current_scope
    territory = Scheduling.get_territory!(scope, id)
    changeset = Scheduling.change_territory(territory)

    socket
    |> assign(:page_title, "Edit Territory")
    |> assign(:territory, territory)
    |> assign(:form, to_form(changeset))
  end

  defp load_data(socket) do
    scope = socket.assigns.current_scope
    territories = Scheduling.list_territories(scope)

    socket
    |> assign(:page_title, "Territories")
    |> assign(:territories, territories)
  end

  @impl true
  def handle_event("validate", %{"territory" => params}, socket) do
    changeset =
      socket.assigns.territory
      |> Scheduling.change_territory(params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :form, to_form(changeset))}
  end

  def handle_event("save", %{"territory" => params}, socket) do
    save_territory(socket, socket.assigns.live_action, params)
  end

  def handle_event("delete", %{"id" => id}, socket) do
    scope = socket.assigns.current_scope
    territory = Scheduling.get_territory!(scope, id)

    case Scheduling.delete_territory(territory) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Territory deleted successfully")
         |> load_data()}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to delete territory")}
    end
  end

  defp save_territory(socket, :edit, params) do
    case Scheduling.update_territory(socket.assigns.territory, params) do
      {:ok, _territory} ->
        {:noreply,
         socket
         |> put_flash(:info, "Territory updated successfully")
         |> push_patch(to: ~p"/admin/territories")
         |> load_data()}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  defp save_territory(socket, :new, params) do
    scope = socket.assigns.current_scope
    case Scheduling.create_territory(scope, params) do
      {:ok, _territory} ->
        {:noreply,
         socket
         |> put_flash(:info, "Territory created successfully")
         |> push_patch(to: ~p"/admin/territories")
         |> load_data()}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.admin flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="space-y-4">
        <div class="flex justify-between items-center">
          <h2 class="text-lg font-semibold">All Territories</h2>
          <.link navigate={~p"/admin/territories/new"} class="btn btn-primary btn-sm">
            <.icon name="hero-plus" class="size-4" /> Add Territory
          </.link>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <%= if Enum.empty?(@territories) do %>
            <div class="col-span-full card bg-base-100 shadow">
              <div class="card-body text-center text-base-content/60">
                No territories defined. Create your first territory to start accepting orders.
              </div>
            </div>
          <% else %>
            <%= for territory <- @territories do %>
              <.territory_card territory={territory} />
            <% end %>
          <% end %>
        </div>
      </div>

      <.modal :if={@live_action in [:new, :edit]} id="territory-modal" show on_cancel={JS.patch(~p"/admin/territories")}>
        <.modal_content form={@form} territory={@territory} live_action={@live_action} />
      </.modal>
    </Layouts.admin>
    """
  end

  defp modal_content(assigns) do
    ~H"""
    <h3 class="text-lg font-bold mb-4">
      {if @live_action == :new, do: "New Territory", else: "Edit Territory"}
    </h3>
    <form phx-change="validate" phx-submit="save" class="space-y-4">
      <div class="form-control">
        <label class="label"><span class="label-text">Name</span></label>
        <input
          type="text"
          name="territory[name]"
          value={@form[:name].value}
          class="input input-bordered w-full"
          placeholder="e.g., Salt Lake City"
          required
        />
      </div>

      <div class="form-control">
        <label class="label"><span class="label-text">Description</span></label>
        <textarea
          name="territory[description]"
          class="textarea textarea-bordered w-full"
          rows="2"
          placeholder="Brief description of the service area"
        >{@form[:description].value}</textarea>
      </div>

      <div class="grid grid-cols-2 gap-4">
        <div class="form-control">
          <label class="label"><span class="label-text">Center Latitude</span></label>
          <input
            type="number"
            step="0.0001"
            name="territory[center_lat]"
            value={@form[:center_lat].value}
            class="input input-bordered w-full"
            placeholder="40.7608"
            required
          />
        </div>

        <div class="form-control">
          <label class="label"><span class="label-text">Center Longitude</span></label>
          <input
            type="number"
            step="0.0001"
            name="territory[center_lng]"
            value={@form[:center_lng].value}
            class="input input-bordered w-full"
            placeholder="-111.8910"
            required
          />
        </div>
      </div>

      <div class="grid grid-cols-2 gap-4">
        <div class="form-control">
          <label class="label"><span class="label-text">Timezone</span></label>
          <select name="territory[timezone]" class="select select-bordered w-full">
            <option value="America/Denver" selected={@form[:timezone].value == "America/Denver"}>Mountain (America/Denver)</option>
            <option value="America/Los_Angeles" selected={@form[:timezone].value == "America/Los_Angeles"}>Pacific (America/Los_Angeles)</option>
            <option value="America/Chicago" selected={@form[:timezone].value == "America/Chicago"}>Central (America/Chicago)</option>
            <option value="America/New_York" selected={@form[:timezone].value == "America/New_York"}>Eastern (America/New_York)</option>
          </select>
        </div>

        <div class="form-control">
          <label class="label"><span class="label-text">Minimum Notice (hours)</span></label>
          <input
            type="number"
            name="territory[minimum_notice_hours]"
            value={@form[:minimum_notice_hours].value}
            class="input input-bordered w-full"
            min="0"
            required
          />
        </div>
      </div>

      <div class="form-control">
        <label class="label"><span class="label-text">Territory Type</span></label>
        <div class="flex flex-wrap gap-4">
          <label class="label cursor-pointer gap-2">
            <input type="hidden" name="territory[is_far_territory]" value="false" />
            <input
              type="checkbox"
              name="territory[is_far_territory]"
              value="true"
              checked={@form[:is_far_territory].value == true || @form[:is_far_territory].value == "true"}
              class="checkbox checkbox-warning checkbox-sm"
            />
            <span class="label-text">Far Territory</span>
          </label>

          <label class="label cursor-pointer gap-2">
            <input type="hidden" name="territory[is_extended]" value="false" />
            <input
              type="checkbox"
              name="territory[is_extended]"
              value="true"
              checked={@form[:is_extended].value == true || @form[:is_extended].value == "true"}
              class="checkbox checkbox-info checkbox-sm"
            />
            <span class="label-text">Extended</span>
          </label>

          <label class="label cursor-pointer gap-2">
            <input type="hidden" name="territory[is_remote]" value="false" />
            <input
              type="checkbox"
              name="territory[is_remote]"
              value="true"
              checked={@form[:is_remote].value == true || @form[:is_remote].value == "true"}
              class="checkbox checkbox-error checkbox-sm"
            />
            <span class="label-text">Remote</span>
          </label>
        </div>
      </div>

      <div class="form-control">
        <label class="label cursor-pointer justify-start gap-3">
          <input type="hidden" name="territory[active]" value="false" />
          <input
            type="checkbox"
            name="territory[active]"
            value="true"
            checked={@form[:active].value == true || @form[:active].value == "true"}
            class="checkbox checkbox-primary"
          />
          <span class="label-text">Active</span>
        </label>
      </div>

      <div class="modal-action">
        <.link navigate={~p"/admin/territories"} class="btn">Cancel</.link>
        <button type="submit" class="btn btn-primary">Save</button>
      </div>
    </form>
    """
  end

  defp territory_card(assigns) do
    ~H"""
    <div class="card bg-base-100 shadow">
      <div class="card-body">
        <div class="flex items-start justify-between">
          <div>
            <h3 class="font-semibold text-lg">{@territory.name}</h3>
            <p class="text-sm text-base-content/60">{@territory.description}</p>
          </div>
          <div class={"badge #{if @territory.active, do: "badge-success", else: "badge-error"}"}>
            {if @territory.active, do: "Active", else: "Inactive"}
          </div>
        </div>

        <div class="flex flex-wrap gap-1 mt-2">
          <%= if @territory.is_far_territory do %>
            <span class="badge badge-sm badge-warning">Far Territory</span>
          <% end %>
          <%= if Map.get(@territory, :is_extended) do %>
            <span class="badge badge-sm badge-info">Extended</span>
          <% end %>
          <%= if Map.get(@territory, :is_remote) do %>
            <span class="badge badge-sm badge-error">Remote</span>
          <% end %>
        </div>

        <div class="divider my-2"></div>

        <div class="text-sm space-y-1">
          <div class="flex justify-between">
            <span class="text-base-content/60">Timezone:</span>
            <span>{@territory.timezone}</span>
          </div>
          <div class="flex justify-between">
            <span class="text-base-content/60">Min Notice:</span>
            <span>{@territory.minimum_notice_hours} hours</span>
          </div>
          <div class="flex justify-between">
            <span class="text-base-content/60">Coordinates:</span>
            <span class="font-mono text-xs">
              {Decimal.round(@territory.center_lat, 4)}, {Decimal.round(@territory.center_lng, 4)}
            </span>
          </div>
        </div>

        <div class="card-actions justify-end mt-4">
          <.link navigate={~p"/admin/territories/#{@territory.id}/edit"} class="btn btn-ghost btn-sm">Edit</.link>
          <button class="btn btn-primary btn-sm">View Map</button>
        </div>
      </div>
    </div>
    """
  end
end
