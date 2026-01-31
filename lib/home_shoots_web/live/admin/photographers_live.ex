defmodule HomeShootsWeb.Admin.PhotographersLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.Accounts
  alias HomeShoots.Accounts.{User, Photographer}
  alias HomeShoots.Scheduling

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
    |> assign(:page_title, "Photographers")
    |> assign(:photographer, nil)
    |> assign(:form, nil)
    |> assign(:user_form, nil)
    |> assign(:selected_territories, [])
  end

  defp apply_action(socket, :new, _params) do
    photographer = %Photographer{
      hourly_rate: Decimal.new("25.00"),
      per_mile_rate: Decimal.new("0.58"),
      max_daily_shoots: 8,
      active: true
    }
    changeset = Accounts.change_photographer(photographer)
    user_changeset = User.admin_changeset(%User{}, %{})

    socket
    |> assign(:page_title, "New Photographer")
    |> assign(:photographer, photographer)
    |> assign(:form, to_form(changeset, as: "photographer"))
    |> assign(:user_form, to_form(user_changeset, as: "user"))
    |> assign(:selected_territories, [])
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    scope = socket.assigns.current_scope
    photographer = Accounts.get_photographer!(scope, id)
    changeset = Accounts.change_photographer(photographer)
    selected_territory_ids = Enum.map(photographer.territories, & &1.id)

    socket
    |> assign(:page_title, "Edit Photographer")
    |> assign(:photographer, photographer)
    |> assign(:form, to_form(changeset, as: "photographer"))
    |> assign(:user_form, nil)
    |> assign(:selected_territories, selected_territory_ids)
  end

  defp load_data(socket) do
    scope = socket.assigns.current_scope
    photographers = Accounts.list_photographers(scope)
    territories = Scheduling.list_territories(scope)

    socket
    |> assign(:page_title, "Photographers")
    |> assign(:photographers, photographers)
    |> assign(:territories, territories)
  end

  @impl true
  def handle_event("validate", params, socket) do
    photographer_params = params["photographer"] || %{}
    user_params = params["user"] || %{}

    photographer_changeset =
      socket.assigns.photographer
      |> Accounts.change_photographer(photographer_params)
      |> Map.put(:action, :validate)

    socket = assign(socket, :form, to_form(photographer_changeset, as: "photographer"))

    socket =
      if socket.assigns.live_action == :new do
        user_changeset =
          %User{}
          |> User.admin_changeset(user_params)
          |> Map.put(:action, :validate)

        assign(socket, :user_form, to_form(user_changeset, as: "user"))
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_event("toggle_territory", %{"id" => territory_id}, socket) do
    selected = socket.assigns.selected_territories

    new_selected =
      if territory_id in selected do
        List.delete(selected, territory_id)
      else
        [territory_id | selected]
      end

    {:noreply, assign(socket, :selected_territories, new_selected)}
  end

  def handle_event("save", params, socket) do
    save_photographer(socket, socket.assigns.live_action, params)
  end

  def handle_event("delete", %{"id" => id}, socket) do
    scope = socket.assigns.current_scope
    photographer = Accounts.get_photographer!(scope, id)

    case Accounts.delete_photographer(photographer) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Photographer deleted successfully")
         |> load_data()}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to delete photographer")}
    end
  end

  def handle_event("resend_invitation", %{"id" => id}, socket) do
    scope = socket.assigns.current_scope
    photographer = Accounts.get_photographer!(scope, id)
    user = photographer.user

    if is_nil(user.confirmed_at) do
      Accounts.deliver_login_instructions(user, &url(~p"/users/log-in/#{&1}"))

      {:noreply,
       socket
       |> put_flash(:info, "Invitation resent to #{user.email}")}
    else
      {:noreply, put_flash(socket, :info, "User has already confirmed their account")}
    end
  end

  defp save_photographer(socket, :edit, params) do
    scope = socket.assigns.current_scope
    photographer_params = params["photographer"] || %{}

    case Accounts.update_photographer(socket.assigns.photographer, photographer_params) do
      {:ok, photographer} ->
        # Update territory assignments
        update_photographer_territories(scope, photographer, socket.assigns.selected_territories)

        {:noreply,
         socket
         |> put_flash(:info, "Photographer updated successfully")
         |> push_patch(to: ~p"/admin/photographers")
         |> load_data()}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset, as: "photographer"))}
    end
  end

  defp save_photographer(socket, :new, params) do
    scope = socket.assigns.current_scope
    user_params = params["user"] || %{}
    photographer_params = params["photographer"] || %{}

    # Convert string keys to atom keys for user params
    user_attrs = %{
      email: user_params["email"],
      first_name: user_params["first_name"],
      last_name: user_params["last_name"]
    }

    # Convert photographer params
    photographer_attrs = %{
      hourly_rate: photographer_params["hourly_rate"],
      per_mile_rate: photographer_params["per_mile_rate"],
      vehicle_type: photographer_params["vehicle_type"],
      max_daily_shoots: photographer_params["max_daily_shoots"],
      equipment_notes: photographer_params["equipment_notes"],
      active: photographer_params["active"] == "true"
    }

    case Accounts.create_photographer_with_invitation(scope, user_attrs, photographer_attrs) do
      {:ok, %{user: user, photographer: photographer}} ->
        # Send invitation email
        Accounts.deliver_login_instructions(user, &url(~p"/users/log-in/#{&1}"))

        # Assign territories
        assign_photographer_territories(scope, photographer, socket.assigns.selected_territories)

        {:noreply,
         socket
         |> put_flash(:info, "Photographer created successfully. Invitation email sent to #{user.email}")
         |> push_patch(to: ~p"/admin/photographers")
         |> load_data()}

      {:error, %Ecto.Changeset{} = changeset} ->
        # Figure out which form had the error
        if changeset.data.__struct__ == User do
          {:noreply,
           socket
           |> assign(:user_form, to_form(changeset, as: "user"))
           |> put_flash(:error, "Failed to create photographer. Please check the form for errors.")}
        else
          {:noreply,
           socket
           |> assign(:form, to_form(changeset, as: "photographer"))
           |> put_flash(:error, "Failed to create photographer. Please check the form for errors.")}
        end
    end
  end

  defp assign_photographer_territories(scope, photographer, territory_ids) do
    Enum.each(territory_ids, fn territory_id ->
      Scheduling.assign_photographer_to_territory(scope, photographer.id, territory_id)
    end)
  end

  defp update_photographer_territories(scope, photographer, new_territory_ids) do
    # Get current territory IDs
    current_ids = Enum.map(photographer.territories, & &1.id)

    # Remove territories that are no longer selected
    ids_to_remove = current_ids -- new_territory_ids
    Enum.each(ids_to_remove, fn territory_id ->
      remove_photographer_from_territory(photographer.id, territory_id)
    end)

    # Add new territories
    ids_to_add = new_territory_ids -- current_ids
    Enum.each(ids_to_add, fn territory_id ->
      Scheduling.assign_photographer_to_territory(scope, photographer.id, territory_id)
    end)
  end

  defp remove_photographer_from_territory(photographer_id, territory_id) do
    import Ecto.Query
    alias HomeShoots.Repo
    alias HomeShoots.Scheduling.PhotographerTerritory

    from(pt in PhotographerTerritory,
      where: pt.photographer_id == ^photographer_id and pt.territory_id == ^territory_id
    )
    |> Repo.delete_all()
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.admin flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="space-y-4">
        <div class="flex justify-between items-center">
          <h2 class="text-lg font-semibold">All Photographers</h2>
          <.link navigate={~p"/admin/photographers/new"} class="btn btn-primary btn-sm">
            <.icon name="hero-user-plus" class="size-4" /> Add Photographer
          </.link>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <%= if Enum.empty?(@photographers) do %>
            <div class="col-span-full card bg-base-100 shadow">
              <div class="card-body text-center text-base-content/60">
                No photographers yet. Add your first photographer to get started.
              </div>
            </div>
          <% else %>
            <%= for photographer <- @photographers do %>
              <.photographer_card photographer={photographer} />
            <% end %>
          <% end %>
        </div>
      </div>

      <.modal :if={@live_action in [:new, :edit]} id="photographer-modal" show on_cancel={JS.patch(~p"/admin/photographers")}>
        <.modal_content
          form={@form}
          user_form={@user_form}
          photographer={@photographer}
          live_action={@live_action}
          territories={@territories}
          selected_territories={@selected_territories}
        />
      </.modal>
    </Layouts.admin>
    """
  end

  defp modal_content(assigns) do
    ~H"""
    <h3 class="text-lg font-bold mb-4">
      {if @live_action == :new, do: "New Photographer", else: "Edit Photographer"}
    </h3>
    <form phx-change="validate" phx-submit="save" class="space-y-4">
      <%= if @live_action == :edit do %>
        <div class="flex items-center gap-4 mb-4 p-3 bg-base-200 rounded-lg">
          <div class="avatar placeholder">
            <div class="bg-primary text-primary-content rounded-full w-12">
              <span class="text-lg">{get_initials(@photographer.user)}</span>
            </div>
          </div>
          <div>
            <div class="font-semibold">{User.full_name(@photographer.user)}</div>
            <div class="text-sm text-base-content/60">{@photographer.user.email}</div>
          </div>
        </div>
      <% else %>
        <%!-- User Information Section --%>
        <div class="bg-base-200 rounded-lg p-4 space-y-4">
          <h4 class="font-semibold text-sm uppercase tracking-wider text-base-content/70">Account Information</h4>

          <div class="form-control">
            <label class="label"><span class="label-text">Email *</span></label>
            <input
              type="email"
              name="user[email]"
              value={@user_form[:email].value}
              class={"input input-bordered w-full #{if @user_form[:email].errors != [], do: "input-error"}"}
              required
              placeholder="photographer@example.com"
            />
            <%= if @user_form[:email].errors != [] do %>
              <label class="label">
                <span class="label-text-alt text-error">
                  {Enum.map(@user_form[:email].errors, fn {msg, _} -> msg end) |> Enum.join(", ")}
                </span>
              </label>
            <% end %>
          </div>

          <div class="grid grid-cols-2 gap-4">
            <div class="form-control">
              <label class="label"><span class="label-text">First Name *</span></label>
              <input
                type="text"
                name="user[first_name]"
                value={@user_form[:first_name].value}
                class={"input input-bordered w-full #{if @user_form[:first_name].errors != [], do: "input-error"}"}
                required
                placeholder="John"
              />
            </div>

            <div class="form-control">
              <label class="label"><span class="label-text">Last Name *</span></label>
              <input
                type="text"
                name="user[last_name]"
                value={@user_form[:last_name].value}
                class={"input input-bordered w-full #{if @user_form[:last_name].errors != [], do: "input-error"}"}
                required
                placeholder="Doe"
              />
            </div>
          </div>
        </div>
      <% end %>

      <%!-- Photographer Details Section --%>
      <div class="space-y-4">
        <%= if @live_action == :new do %>
          <h4 class="font-semibold text-sm uppercase tracking-wider text-base-content/70">Photographer Details</h4>
        <% end %>

        <div class="grid grid-cols-2 gap-4">
          <div class="form-control">
            <label class="label"><span class="label-text">Hourly Rate ($) *</span></label>
            <input
              type="number"
              step="0.01"
              name="photographer[hourly_rate]"
              value={@form[:hourly_rate].value}
              class="input input-bordered w-full"
              required
            />
          </div>

          <div class="form-control">
            <label class="label"><span class="label-text">Per Mile Rate ($) *</span></label>
            <input
              type="number"
              step="0.01"
              name="photographer[per_mile_rate]"
              value={@form[:per_mile_rate].value}
              class="input input-bordered w-full"
              required
            />
          </div>
        </div>

        <div class="grid grid-cols-2 gap-4">
          <div class="form-control">
            <label class="label"><span class="label-text">Vehicle Type</span></label>
            <select name="photographer[vehicle_type]" class="select select-bordered w-full">
              <option value="">Select vehicle...</option>
              <option value="car" selected={to_string(@form[:vehicle_type].value) == "car"}>Car</option>
              <option value="suv" selected={to_string(@form[:vehicle_type].value) == "suv"}>SUV</option>
              <option value="truck" selected={to_string(@form[:vehicle_type].value) == "truck"}>Truck</option>
              <option value="van" selected={to_string(@form[:vehicle_type].value) == "van"}>Van</option>
            </select>
          </div>

          <div class="form-control">
            <label class="label"><span class="label-text">Max Daily Shoots</span></label>
            <input
              type="number"
              name="photographer[max_daily_shoots]"
              value={@form[:max_daily_shoots].value}
              class="input input-bordered w-full"
              min="1"
              max="20"
              required
            />
          </div>
        </div>

        <div class="form-control">
          <label class="label"><span class="label-text">Equipment Notes</span></label>
          <textarea
            name="photographer[equipment_notes]"
            class="textarea textarea-bordered w-full"
            rows="2"
            placeholder="Camera gear, drones, etc."
          >{@form[:equipment_notes].value}</textarea>
        </div>

        <div class="form-control">
          <label class="label cursor-pointer justify-start gap-3">
            <input type="hidden" name="photographer[active]" value="false" />
            <input
              type="checkbox"
              name="photographer[active]"
              value="true"
              checked={@form[:active].value == true || @form[:active].value == "true"}
              class="checkbox checkbox-primary"
            />
            <span class="label-text">Active</span>
          </label>
        </div>
      </div>

      <%!-- Territory Assignment Section --%>
      <div class="space-y-2">
        <h4 class="font-semibold text-sm uppercase tracking-wider text-base-content/70">Territory Assignments</h4>
        <p class="text-sm text-base-content/60">Select the territories this photographer can serve.</p>

        <div class="flex flex-wrap gap-2 p-3 bg-base-200 rounded-lg min-h-[60px]">
          <%= if Enum.empty?(@territories) do %>
            <span class="text-sm text-base-content/50">No territories available. Create territories first.</span>
          <% else %>
            <%= for territory <- @territories do %>
              <button
                type="button"
                phx-click="toggle_territory"
                phx-value-id={territory.id}
                class={"badge badge-lg cursor-pointer transition-all #{if territory.id in @selected_territories, do: "badge-primary", else: "badge-outline"}"}
              >
                {territory.name}
                <%= if territory.id in @selected_territories do %>
                  <.icon name="hero-check" class="size-3 ml-1" />
                <% end %>
              </button>
            <% end %>
          <% end %>
        </div>
      </div>

      <div class="modal-action">
        <.link navigate={~p"/admin/photographers"} class="btn">Cancel</.link>
        <button type="submit" class="btn btn-primary">
          {if @live_action == :new, do: "Create & Send Invitation", else: "Save Changes"}
        </button>
      </div>
    </form>
    """
  end

  defp photographer_card(assigns) do
    ~H"""
    <div class="card bg-base-100 shadow">
      <div class="card-body">
        <div class="flex items-start gap-4">
          <div class="avatar placeholder">
            <div class="bg-primary text-primary-content rounded-full w-12">
              <span class="text-lg">{get_initials(@photographer.user)}</span>
            </div>
          </div>
          <div class="flex-1">
            <h3 class="font-semibold">{User.full_name(@photographer.user)}</h3>
            <p class="text-sm text-base-content/60">{@photographer.user.email}</p>
            <div class="mt-2 flex flex-wrap gap-1">
              <span class={"badge badge-sm #{if @photographer.active, do: "badge-success", else: "badge-error"}"}>
                {if @photographer.active, do: "Active", else: "Inactive"}
              </span>
              <span class="badge badge-sm badge-outline">
                ${Decimal.to_string(@photographer.hourly_rate)}/hr
              </span>
              <%= if is_nil(@photographer.user.confirmed_at) do %>
                <span class="badge badge-sm badge-warning">Pending Invitation</span>
              <% end %>
            </div>
            <%= if length(@photographer.territories) > 0 do %>
              <div class="mt-2 flex flex-wrap gap-1">
                <%= for territory <- @photographer.territories do %>
                  <span class="badge badge-sm badge-ghost">{territory.name}</span>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>

        <div class="divider my-2"></div>

        <div class="text-sm space-y-1">
          <div class="flex justify-between">
            <span class="text-base-content/60">Vehicle:</span>
            <span class="capitalize">{@photographer.vehicle_type || "Not specified"}</span>
          </div>
          <div class="flex justify-between">
            <span class="text-base-content/60">Max Daily Shoots:</span>
            <span>{@photographer.max_daily_shoots}</span>
          </div>
        </div>

        <div class="card-actions justify-end mt-4">
          <%= if is_nil(@photographer.user.confirmed_at) do %>
            <button
              phx-click="resend_invitation"
              phx-value-id={@photographer.id}
              class="btn btn-ghost btn-sm"
            >
              <.icon name="hero-envelope" class="size-4" /> Resend Invitation
            </button>
          <% end %>
          <.link navigate={~p"/admin/photographers/#{@photographer.id}/edit"} class="btn btn-ghost btn-sm">Edit</.link>
          <button class="btn btn-primary btn-sm">View Schedule</button>
        </div>
      </div>
    </div>
    """
  end

  defp get_initials(%{first_name: first, last_name: last}) when is_binary(first) and is_binary(last) do
    "#{String.first(first)}#{String.first(last)}"
  end
  defp get_initials(_), do: "?"
end
