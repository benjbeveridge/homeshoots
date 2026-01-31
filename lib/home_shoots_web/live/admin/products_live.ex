defmodule HomeShootsWeb.Admin.ProductsLive do
  use HomeShootsWeb, :live_view

  alias HomeShoots.Catalog
  alias HomeShoots.Catalog.{Product, AddOn}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Products")
     |> assign(:active_tab, "products")
     |> assign(:show_modal, false)
     |> assign(:editing, nil)
     |> assign(:form, nil)
     |> load_data()}
  end

  defp load_data(socket) do
    scope = socket.assigns.current_scope
    socket
    |> assign(:products, Catalog.list_products(scope))
    |> assign(:add_ons, Catalog.list_add_ons(scope))
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:show_modal, false)
    |> assign(:editing, nil)
  end

  defp apply_action(socket, :edit_product, %{"id" => id}) do
    scope = socket.assigns.current_scope
    product = Catalog.get_product!(scope, id)
    changeset = Catalog.change_product(product)

    socket
    |> assign(:show_modal, true)
    |> assign(:editing, {:product, product})
    |> assign(:form, to_form(changeset))
  end

  defp apply_action(socket, :new_product, _params) do
    changeset = Catalog.change_product(%Product{})

    socket
    |> assign(:show_modal, true)
    |> assign(:editing, {:product, nil})
    |> assign(:form, to_form(changeset))
  end

  defp apply_action(socket, :edit_add_on, %{"id" => id}) do
    scope = socket.assigns.current_scope
    add_on = Catalog.get_add_on!(scope, id)
    changeset = Catalog.change_add_on(add_on)

    socket
    |> assign(:show_modal, true)
    |> assign(:editing, {:add_on, add_on})
    |> assign(:form, to_form(changeset))
  end

  defp apply_action(socket, :new_add_on, _params) do
    changeset = Catalog.change_add_on(%AddOn{})

    socket
    |> assign(:show_modal, true)
    |> assign(:editing, {:add_on, nil})
    |> assign(:form, to_form(changeset))
  end

  defp apply_action(socket, _, _params), do: socket

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("validate", %{"product" => params}, socket) do
    {_, entity} = socket.assigns.editing
    product = entity || %Product{}
    changeset = Catalog.change_product(product, params) |> Map.put(:action, :validate)
    {:noreply, assign(socket, :form, to_form(changeset))}
  end

  @impl true
  def handle_event("validate", %{"add_on" => params}, socket) do
    {_, entity} = socket.assigns.editing
    add_on = entity || %AddOn{}
    changeset = Catalog.change_add_on(add_on, params) |> Map.put(:action, :validate)
    {:noreply, assign(socket, :form, to_form(changeset))}
  end

  @impl true
  def handle_event("save", %{"product" => params}, socket) do
    {_, entity} = socket.assigns.editing
    save_product(socket, entity, params)
  end

  @impl true
  def handle_event("save", %{"add_on" => params}, socket) do
    {_, entity} = socket.assigns.editing
    save_add_on(socket, entity, params)
  end

  @impl true
  def handle_event("delete", %{"type" => "product", "id" => id}, socket) do
    scope = socket.assigns.current_scope
    product = Catalog.get_product!(scope, id)

    case Catalog.delete_product(product) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Product deleted successfully")
         |> load_data()
         |> push_patch(to: ~p"/admin/products")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not delete product")}
    end
  end

  @impl true
  def handle_event("delete", %{"type" => "add_on", "id" => id}, socket) do
    scope = socket.assigns.current_scope
    add_on = Catalog.get_add_on!(scope, id)

    case Catalog.delete_add_on(add_on) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Add-on deleted successfully")
         |> load_data()
         |> push_patch(to: ~p"/admin/products")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not delete add-on")}
    end
  end

  defp save_product(socket, nil, params) do
    scope = socket.assigns.current_scope
    case Catalog.create_product(scope, params) do
      {:ok, _product} ->
        {:noreply,
         socket
         |> put_flash(:info, "Product created successfully")
         |> load_data()
         |> push_patch(to: ~p"/admin/products")}

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  defp save_product(socket, product, params) do
    case Catalog.update_product(product, params) do
      {:ok, _product} ->
        {:noreply,
         socket
         |> put_flash(:info, "Product updated successfully")
         |> load_data()
         |> push_patch(to: ~p"/admin/products")}

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  defp save_add_on(socket, nil, params) do
    scope = socket.assigns.current_scope
    case Catalog.create_add_on(scope, params) do
      {:ok, _add_on} ->
        {:noreply,
         socket
         |> put_flash(:info, "Add-on created successfully")
         |> load_data()
         |> push_patch(to: ~p"/admin/products")}

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  defp save_add_on(socket, add_on, params) do
    case Catalog.update_add_on(add_on, params) do
      {:ok, _add_on} ->
        {:noreply,
         socket
         |> put_flash(:info, "Add-on updated successfully")
         |> load_data()
         |> push_patch(to: ~p"/admin/products")}

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.admin flash={@flash} current_scope={@current_scope} page_title={@page_title}>
      <div class="space-y-4">
        <div class="flex justify-between items-center">
          <div role="tablist" class="tabs tabs-boxed">
            <button
              role="tab"
              class={"tab #{if @active_tab == "products", do: "tab-active"}"}
              phx-click="switch_tab"
              phx-value-tab="products"
            >
              Products ({length(@products)})
            </button>
            <button
              role="tab"
              class={"tab #{if @active_tab == "add_ons", do: "tab-active"}"}
              phx-click="switch_tab"
              phx-value-tab="add_ons"
            >
              Add-ons ({length(@add_ons)})
            </button>
          </div>
          <%= if @active_tab == "products" do %>
            <.link patch={~p"/admin/products/new"} class="btn btn-primary btn-sm">
              <.icon name="hero-plus" class="size-4" /> Add Product
            </.link>
          <% else %>
            <.link patch={~p"/admin/products/add-ons/new"} class="btn btn-primary btn-sm">
              <.icon name="hero-plus" class="size-4" /> Add Add-on
            </.link>
          <% end %>
        </div>

        <%= if @active_tab == "products" do %>
          <.products_grid products={@products} />
        <% else %>
          <.add_ons_grid add_ons={@add_ons} />
        <% end %>
      </div>

      <.modal :if={@show_modal && @editing} id="edit-modal" show on_cancel={JS.patch(~p"/admin/products")}>
        <.modal_content editing={@editing} form={@form} />
      </.modal>
    </Layouts.admin>
    """
  end

  defp modal_content(%{editing: {:product, _product}} = assigns) do
    ~H"""
    <h3 class="text-lg font-bold mb-4">
      <%= if @editing |> elem(1), do: "Edit Product", else: "New Product" %>
    </h3>
    <.form for={@form} phx-change="validate" phx-submit="save" class="space-y-4">
      <div class="form-control">
        <label class="label"><span class="label-text">Name</span></label>
        <.input field={@form[:name]} type="text" class="input input-bordered w-full" />
      </div>

      <div class="form-control">
        <label class="label"><span class="label-text">Slug</span></label>
        <.input field={@form[:slug]} type="text" class="input input-bordered w-full" placeholder="auto-generated if empty" />
      </div>

      <div class="form-control">
        <label class="label"><span class="label-text">Description</span></label>
        <.input field={@form[:description]} type="textarea" class="textarea textarea-bordered w-full" rows="3" />
      </div>

      <div class="form-control">
        <label class="label"><span class="label-text">Category</span></label>
        <.input field={@form[:category]} type="select" class="select select-bordered w-full" options={category_options()} />
      </div>

      <div class="grid grid-cols-2 gap-4">
        <div class="form-control">
          <label class="label"><span class="label-text">Base Price ($)</span></label>
          <.input field={@form[:base_price]} type="number" step="0.01" class="input input-bordered w-full" />
        </div>
        <div class="form-control">
          <label class="label"><span class="label-text">Duration (minutes)</span></label>
          <.input field={@form[:duration_minutes]} type="number" class="input input-bordered w-full" />
        </div>
      </div>

      <div class="grid grid-cols-2 gap-4">
        <div class="form-control">
          <label class="label"><span class="label-text">Deliverable Count</span></label>
          <.input field={@form[:deliverable_count]} type="number" class="input input-bordered w-full" />
        </div>
        <div class="form-control">
          <label class="label"><span class="label-text">Turnaround (hours)</span></label>
          <.input field={@form[:turnaround_hours]} type="number" class="input input-bordered w-full" />
        </div>
      </div>

      <div class="form-control">
        <label class="label cursor-pointer justify-start gap-2">
          <.input field={@form[:active]} type="checkbox" class="checkbox" />
          <span class="label-text">Active</span>
        </label>
      </div>

      <div class="modal-action">
        <.link patch={~p"/admin/products"} class="btn">Cancel</.link>
        <button type="submit" class="btn btn-primary">Save</button>
      </div>
    </.form>
    """
  end

  defp modal_content(%{editing: {:add_on, _add_on}} = assigns) do
    ~H"""
    <h3 class="text-lg font-bold mb-4">
      <%= if @editing |> elem(1), do: "Edit Add-on", else: "New Add-on" %>
    </h3>
    <.form for={@form} phx-change="validate" phx-submit="save" class="space-y-4">
      <div class="form-control">
        <label class="label"><span class="label-text">Name</span></label>
        <.input field={@form[:name]} type="text" class="input input-bordered w-full" />
      </div>

      <div class="form-control">
        <label class="label"><span class="label-text">Slug</span></label>
        <.input field={@form[:slug]} type="text" class="input input-bordered w-full" placeholder="auto-generated if empty" />
      </div>

      <div class="form-control">
        <label class="label"><span class="label-text">Description</span></label>
        <.input field={@form[:description]} type="textarea" class="textarea textarea-bordered w-full" rows="3" />
      </div>

      <div class="grid grid-cols-2 gap-4">
        <div class="form-control">
          <label class="label"><span class="label-text">Price ($)</span></label>
          <.input field={@form[:price]} type="number" step="0.01" class="input input-bordered w-full" />
        </div>
        <div class="form-control">
          <label class="label"><span class="label-text">Additional Duration (min)</span></label>
          <.input field={@form[:additional_duration]} type="number" class="input input-bordered w-full" />
        </div>
      </div>

      <div class="form-control">
        <label class="label cursor-pointer justify-start gap-2">
          <.input field={@form[:is_upsell]} type="checkbox" class="checkbox" />
          <span class="label-text">Is Upsell (shown contextually)</span>
        </label>
      </div>

      <div class="form-control">
        <label class="label cursor-pointer justify-start gap-2">
          <.input field={@form[:active]} type="checkbox" class="checkbox" />
          <span class="label-text">Active</span>
        </label>
      </div>

      <div class="modal-action">
        <.link patch={~p"/admin/products"} class="btn">Cancel</.link>
        <button type="submit" class="btn btn-primary">Save</button>
      </div>
    </.form>
    """
  end

  defp products_grid(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
      <%= if Enum.empty?(@products) do %>
        <div class="col-span-full card bg-base-100 shadow">
          <div class="card-body text-center text-base-content/60">
            No products defined. Create your first product to start selling.
          </div>
        </div>
      <% else %>
        <%= for product <- @products do %>
          <.product_card product={product} />
        <% end %>
      <% end %>
    </div>
    """
  end

  defp product_card(assigns) do
    category_colors = %{
      "photography" => "badge-primary",
      "video" => "badge-secondary",
      "drone" => "badge-accent",
      "3d_tour" => "badge-info",
      "virtual_staging" => "badge-warning",
      "floor_plan" => "badge-success"
    }

    assigns = assign(assigns, :category_class, category_colors[assigns.product.category] || "badge-ghost")

    ~H"""
    <div class="card bg-base-100 shadow">
      <div class="card-body">
        <div class="flex items-start justify-between">
          <div>
            <span class={"badge badge-sm #{@category_class} mb-2"}>{@product.category}</span>
            <h3 class="font-semibold">{@product.name}</h3>
            <p class="text-sm text-base-content/60 line-clamp-2">{@product.description}</p>
          </div>
        </div>

        <div class="divider my-2"></div>

        <div class="grid grid-cols-2 gap-2 text-sm">
          <div>
            <span class="text-base-content/60 block">Price</span>
            <span class="font-semibold text-lg">${Decimal.to_string(@product.base_price)}</span>
          </div>
          <div>
            <span class="text-base-content/60 block">Duration</span>
            <span class="font-semibold">{@product.duration_minutes} min</span>
          </div>
          <%= if @product.deliverable_count do %>
            <div>
              <span class="text-base-content/60 block">Deliverables</span>
              <span class="font-semibold">{@product.deliverable_count}</span>
            </div>
          <% end %>
          <div>
            <span class="text-base-content/60 block">Turnaround</span>
            <span class="font-semibold">{@product.turnaround_hours}h</span>
          </div>
        </div>

        <div class="card-actions justify-end mt-4">
          <button
            class="btn btn-ghost btn-sm text-error"
            phx-click="delete"
            phx-value-type="product"
            phx-value-id={@product.id}
            data-confirm="Are you sure you want to delete this product?"
          >
            Delete
          </button>
          <.link patch={~p"/admin/products/#{@product.id}/edit"} class="btn btn-ghost btn-sm">
            Edit
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp add_ons_grid(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
      <%= if Enum.empty?(@add_ons) do %>
        <div class="col-span-full card bg-base-100 shadow">
          <div class="card-body text-center text-base-content/60">
            No add-ons defined. Create add-ons to offer additional services.
          </div>
        </div>
      <% else %>
        <%= for add_on <- @add_ons do %>
          <.add_on_card add_on={add_on} />
        <% end %>
      <% end %>
    </div>
    """
  end

  defp add_on_card(assigns) do
    ~H"""
    <div class="card bg-base-100 shadow">
      <div class="card-body">
        <div class="flex items-start justify-between">
          <div>
            <h3 class="font-semibold">{@add_on.name}</h3>
            <p class="text-sm text-base-content/60">{@add_on.description}</p>
          </div>
          <%= if @add_on.is_upsell do %>
            <span class="badge badge-accent badge-sm">Upsell</span>
          <% end %>
        </div>

        <div class="divider my-2"></div>

        <div class="flex justify-between text-sm">
          <div>
            <span class="text-base-content/60 block">Price</span>
            <span class="font-semibold text-lg">+${Decimal.to_string(@add_on.price)}</span>
          </div>
          <%= if @add_on.additional_duration > 0 do %>
            <div class="text-right">
              <span class="text-base-content/60 block">Extra Time</span>
              <span class="font-semibold">+{@add_on.additional_duration} min</span>
            </div>
          <% end %>
        </div>

        <div class="card-actions justify-end mt-4">
          <button
            class="btn btn-ghost btn-sm text-error"
            phx-click="delete"
            phx-value-type="add_on"
            phx-value-id={@add_on.id}
            data-confirm="Are you sure you want to delete this add-on?"
          >
            Delete
          </button>
          <.link patch={~p"/admin/products/add-ons/#{@add_on.id}/edit"} class="btn btn-ghost btn-sm">
            Edit
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp category_options do
    [
      {"Photography", "photography"},
      {"Video", "video"},
      {"Drone", "drone"},
      {"3D Tour", "3d_tour"},
      {"Virtual Staging", "virtual_staging"},
      {"Floor Plan", "floor_plan"},
      {"Other", "other"}
    ]
  end
end
