defmodule HomeShootsWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use HomeShootsWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="navbar bg-base-100 border-b border-base-300 px-4 sm:px-6 lg:px-8">
      <div class="flex-1">
        <a href="/" class="flex items-center gap-2">
          <.icon name="hero-camera" class="size-8 text-primary" />
          <span class="text-xl font-bold">HomeShoots</span>
        </a>
      </div>
      <div class="flex-none">
        <ul class="flex flex-row px-1 space-x-2 items-center">
          <%= if @current_scope && @current_scope.user do %>
            <li>
              <.link href={~p"/dashboard"} class="btn btn-ghost btn-sm">Dashboard</.link>
            </li>
            <li>
              <.link href={~p"/users/settings"} class="btn btn-ghost btn-sm">Settings</.link>
            </li>
            <li>
              <.link href={~p"/users/log-out"} method="delete" class="btn btn-ghost btn-sm">Log out</.link>
            </li>
          <% else %>
            <li>
              <.link href={~p"/book"} class="btn btn-ghost btn-sm">Book Now</.link>
            </li>
            <li>
              <.link href={~p"/users/log-in"} class="btn btn-ghost btn-sm">Log in</.link>
            </li>
            <li>
              <.link href={~p"/register"} class="btn btn-primary btn-sm">Get Started</.link>
            </li>
          <% end %>
          <li>
            <.theme_toggle />
          </li>
        </ul>
      </div>
    </header>

    <main>
      {render_slot(@inner_block)}
    </main>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Renders the admin layout with sidebar navigation.

  ## Examples

      <Layouts.admin flash={@flash} current_scope={@current_scope}>
        <h1>Admin Content</h1>
      </Layouts.admin>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :current_scope, :map, default: nil, doc: "the current scope with user"
  attr :page_title, :string, default: nil, doc: "the page title"

  slot :inner_block, required: true

  def admin(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-slate-50 via-purple-50 to-indigo-50 dark:from-slate-900 dark:via-purple-950 dark:to-indigo-950">
      <!-- Top Navigation -->
      <nav class="bg-white/80 dark:bg-slate-800/80 backdrop-blur-xl border-b border-slate-200/50 dark:border-slate-700/50 sticky top-0 z-50">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between h-16">
            <div class="flex items-center gap-8">
              <a href={~p"/admin"} class="flex items-center gap-3 group">
                <div class="relative">
                  <div class="absolute inset-0 bg-gradient-to-br from-purple-500 to-indigo-600 rounded-xl blur-lg opacity-50 group-hover:opacity-75 transition-opacity"></div>
                  <div class="relative bg-gradient-to-br from-purple-500 to-indigo-600 p-2 rounded-xl">
                    <.icon name="hero-camera" class="size-5 text-white" />
                  </div>
                </div>
                <div>
                  <span class="text-lg font-bold bg-gradient-to-r from-slate-800 to-slate-600 dark:from-white dark:to-slate-300 bg-clip-text text-transparent">HomeShoots</span>
                  <span class="block text-[10px] uppercase tracking-[0.2em] text-purple-600 dark:text-purple-400 font-semibold -mt-1">Admin</span>
                </div>
              </a>

              <div class="hidden lg:flex items-center gap-1">
                <.link href={~p"/admin"} class="px-3 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  Dashboard
                </.link>
                <.link href={~p"/admin/orders"} class="px-3 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  Orders
                </.link>
                <.link href={~p"/admin/photographers"} class="px-3 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  Photographers
                </.link>
                <.link href={~p"/admin/territories"} class="px-3 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  Territories
                </.link>
                <.link href={~p"/admin/products"} class="px-3 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  Products
                </.link>
                <.link href={~p"/admin/pricing"} class="px-3 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  Pricing
                </.link>
              </div>
            </div>

            <div class="flex items-center gap-4">
              <.theme_toggle />
              <div class="dropdown dropdown-end">
                <div tabindex="0" role="button" class="flex items-center gap-3 cursor-pointer hover:opacity-80 transition-opacity">
                  <div class="text-right hidden sm:block">
                    <div class="text-sm font-medium text-slate-700 dark:text-slate-200">
                      {user_display_name(@current_scope)}
                    </div>
                    <div class="text-xs text-slate-500 dark:text-slate-400">
                      {@current_scope && @current_scope.user.email}
                    </div>
                  </div>
                  <div class="w-10 h-10 rounded-full bg-gradient-to-br from-purple-500 to-indigo-600 flex items-center justify-center">
                    <span class="text-white font-semibold text-sm">{user_initials(@current_scope)}</span>
                  </div>
                  <.icon name="hero-chevron-down" class="size-4 text-slate-500 dark:text-slate-400 hidden sm:block" />
                </div>
                <ul tabindex="0" class="dropdown-content z-[1] menu p-2 shadow-lg bg-white dark:bg-slate-800 rounded-xl w-52 mt-2 border border-slate-200 dark:border-slate-700">
                  <li class="menu-title px-4 py-2 border-b border-slate-100 dark:border-slate-700 sm:hidden">
                    <div class="text-sm font-medium text-slate-700 dark:text-slate-200">
                      {user_display_name(@current_scope)}
                    </div>
                    <div class="text-xs text-slate-500 dark:text-slate-400 font-normal">
                      {@current_scope && @current_scope.user.email}
                    </div>
                  </li>
                  <!-- Mobile nav links -->
                  <li class="lg:hidden">
                    <.link href={~p"/admin"} class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-home" class="size-4" />
                      Dashboard
                    </.link>
                  </li>
                  <li class="lg:hidden">
                    <.link href={~p"/admin/orders"} class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-clipboard-document-list" class="size-4" />
                      Orders
                    </.link>
                  </li>
                  <li class="lg:hidden">
                    <.link href={~p"/admin/photographers"} class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-users" class="size-4" />
                      Photographers
                    </.link>
                  </li>
                  <li class="lg:hidden">
                    <.link href={~p"/admin/territories"} class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-map" class="size-4" />
                      Territories
                    </.link>
                  </li>
                  <li class="lg:hidden">
                    <.link href={~p"/admin/products"} class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-shopping-bag" class="size-4" />
                      Products
                    </.link>
                  </li>
                  <li class="lg:hidden">
                    <.link href={~p"/admin/pricing"} class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-currency-dollar" class="size-4" />
                      Pricing
                    </.link>
                  </li>
                  <li class="lg:hidden border-t border-slate-100 dark:border-slate-700 mt-1 pt-1"></li>
                  <li>
                    <.link href={~p"/users/settings"} class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-cog-6-tooth" class="size-4" />
                      Settings
                    </.link>
                  </li>
                  <li>
                    <.link href={~p"/users/log-out"} method="delete" class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-arrow-right-on-rectangle" class="size-4" />
                      Sign out
                    </.link>
                  </li>
                </ul>
              </div>
            </div>
          </div>
        </div>
      </nav>

      <!-- Page Header -->
      <header class="border-b border-slate-200/50 dark:border-slate-700/50 bg-white/40 dark:bg-slate-800/40">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <h1 class="text-2xl font-bold text-slate-800 dark:text-white tracking-tight">{@page_title || "Dashboard"}</h1>
        </div>
      </header>

      <!-- Main Content -->
      <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {render_slot(@inner_block)}
      </main>
    </div>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Renders the photographer layout with navigation.

  ## Examples

      <Layouts.photographer flash={@flash} current_scope={@current_scope}>
        <h1>Photographer Content</h1>
      </Layouts.photographer>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :current_scope, :map, default: nil, doc: "the current scope with user"
  attr :page_title, :string, default: nil, doc: "the page title"

  slot :inner_block, required: true

  def photographer(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-slate-50 via-stone-50 to-zinc-100 dark:from-slate-900 dark:via-stone-900 dark:to-zinc-900">
      <!-- Top Navigation -->
      <nav class="bg-white/80 dark:bg-slate-800/80 backdrop-blur-xl border-b border-slate-200/50 dark:border-slate-700/50 sticky top-0 z-50">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between h-16">
            <div class="flex items-center gap-8">
              <a href={~p"/photographer"} class="flex items-center gap-3 group">
                <div class="relative">
                  <div class="absolute inset-0 bg-gradient-to-br from-amber-400 to-orange-500 rounded-xl blur-lg opacity-50 group-hover:opacity-75 transition-opacity"></div>
                  <div class="relative bg-gradient-to-br from-amber-400 to-orange-500 p-2 rounded-xl">
                    <.icon name="hero-camera" class="size-5 text-white" />
                  </div>
                </div>
                <div>
                  <span class="text-lg font-bold bg-gradient-to-r from-slate-800 to-slate-600 dark:from-white dark:to-slate-300 bg-clip-text text-transparent">HomeShoots</span>
                  <span class="block text-[10px] uppercase tracking-[0.2em] text-amber-600 dark:text-amber-400 font-semibold -mt-1">Photographer</span>
                </div>
              </a>

              <div class="hidden md:flex items-center gap-1">
                <.link href={~p"/photographer"} class="px-4 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  Dashboard
                </.link>
                <.link href={~p"/photographer/schedule"} class="px-4 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  Schedule
                </.link>
              </div>
            </div>

            <div class="flex items-center gap-4">
              <.theme_toggle />
              <div class="dropdown dropdown-end">
                <div tabindex="0" role="button" class="flex items-center gap-3 cursor-pointer hover:opacity-80 transition-opacity">
                  <div class="text-right hidden sm:block">
                    <div class="text-sm font-medium text-slate-700 dark:text-slate-200">
                      {user_display_name(@current_scope)}
                    </div>
                    <div class="text-xs text-slate-500 dark:text-slate-400">
                      {@current_scope && @current_scope.user.email}
                    </div>
                  </div>
                  <div class="w-10 h-10 rounded-full bg-gradient-to-br from-amber-400 to-orange-500 flex items-center justify-center">
                    <span class="text-white font-semibold text-sm">{user_initials(@current_scope)}</span>
                  </div>
                  <.icon name="hero-chevron-down" class="size-4 text-slate-500 dark:text-slate-400 hidden sm:block" />
                </div>
                <ul tabindex="0" class="dropdown-content z-[1] menu p-2 shadow-lg bg-white dark:bg-slate-800 rounded-xl w-52 mt-2 border border-slate-200 dark:border-slate-700">
                  <li class="menu-title px-4 py-2 border-b border-slate-100 dark:border-slate-700 sm:hidden">
                    <div class="text-sm font-medium text-slate-700 dark:text-slate-200">
                      {user_display_name(@current_scope)}
                    </div>
                    <div class="text-xs text-slate-500 dark:text-slate-400 font-normal">
                      {@current_scope && @current_scope.user.email}
                    </div>
                  </li>
                  <li>
                    <.link href={~p"/users/settings"} class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-cog-6-tooth" class="size-4" />
                      Settings
                    </.link>
                  </li>
                  <li>
                    <.link href={~p"/users/log-out"} method="delete" class="flex items-center gap-2 text-slate-700 dark:text-slate-200 hover:bg-slate-100 dark:hover:bg-slate-700">
                      <.icon name="hero-arrow-right-on-rectangle" class="size-4" />
                      Sign out
                    </.link>
                  </li>
                </ul>
              </div>
            </div>
          </div>
        </div>
      </nav>

      <!-- Page Header -->
      <header class="border-b border-slate-200/50 dark:border-slate-700/50 bg-white/40 dark:bg-slate-800/40">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <h1 class="text-2xl font-bold text-slate-800 dark:text-white tracking-tight">{@page_title || "Dashboard"}</h1>
        </div>
      </header>

      <!-- Main Content -->
      <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {render_slot(@inner_block)}
      </main>
    </div>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Renders the client layout with navigation.

  ## Examples

      <Layouts.client flash={@flash} current_scope={@current_scope}>
        <h1>Client Content</h1>
      </Layouts.client>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :current_scope, :map, default: nil, doc: "the current scope with user"
  attr :page_title, :string, default: nil, doc: "the page title"

  slot :inner_block, required: true

  def client(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-blue-50 via-indigo-50 to-slate-50 dark:from-slate-900 dark:via-indigo-950 dark:to-slate-900">
      <!-- Top Navigation -->
      <nav class="bg-white/80 dark:bg-slate-800/80 backdrop-blur-xl border-b border-slate-200/50 dark:border-slate-700/50 sticky top-0 z-50">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between h-16">
            <div class="flex items-center gap-8">
              <a href={~p"/dashboard"} class="flex items-center gap-3 group">
                <div class="relative">
                  <div class="absolute inset-0 bg-gradient-to-br from-blue-500 to-indigo-600 rounded-xl blur-lg opacity-50 group-hover:opacity-75 transition-opacity"></div>
                  <div class="relative bg-gradient-to-br from-blue-500 to-indigo-600 p-2 rounded-xl">
                    <.icon name="hero-camera" class="size-5 text-white" />
                  </div>
                </div>
                <span class="text-lg font-bold bg-gradient-to-r from-slate-800 to-slate-600 dark:from-white dark:to-slate-300 bg-clip-text text-transparent">HomeShoots</span>
              </a>

              <div class="hidden md:flex items-center gap-1">
                <.link href={~p"/dashboard"} class="px-4 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  Dashboard
                </.link>
                <.link href={~p"/dashboard/bookings"} class="px-4 py-2 rounded-lg text-sm font-medium text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700/50 hover:text-slate-900 dark:hover:text-white transition-all">
                  My Bookings
                </.link>
                <.link href={~p"/book"} class="px-4 py-2 rounded-lg text-sm font-medium bg-gradient-to-r from-blue-500 to-indigo-600 text-white hover:from-blue-600 hover:to-indigo-700 transition-all shadow-lg shadow-blue-500/25">
                  Book a Shoot
                </.link>
              </div>
            </div>

            <div class="flex items-center gap-4">
              <.theme_toggle />
              <div class="flex items-center gap-3">
                <div class="text-right hidden sm:block">
                  <div class="text-sm font-medium text-slate-700 dark:text-slate-200">{@current_scope && @current_scope.user.email}</div>
                  <.link href={~p"/users/log-out"} method="delete" class="text-xs text-slate-500 dark:text-slate-400 hover:text-blue-600 dark:hover:text-blue-400 transition-colors">
                    Sign out
                  </.link>
                </div>
                <div class="w-10 h-10 rounded-full bg-gradient-to-br from-blue-500 to-indigo-600 flex items-center justify-center">
                  <.icon name="hero-user" class="size-5 text-white" />
                </div>
              </div>
            </div>
          </div>
        </div>
      </nav>

      <!-- Page Header -->
      <header class="border-b border-slate-200/50 dark:border-slate-700/50 bg-white/40 dark:bg-slate-800/40">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <h1 class="text-2xl font-bold text-slate-800 dark:text-white tracking-tight">{@page_title || "Dashboard"}</h1>
        </div>
      </header>

      <!-- Main Content -->
      <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {render_slot(@inner_block)}
      </main>
    </div>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end

  defp user_display_name(nil), do: ""
  defp user_display_name(%{user: nil}), do: ""
  defp user_display_name(%{user: user}) do
    if user.first_name && user.last_name do
      "#{user.first_name} #{user.last_name}"
    else
      user.email
    end
  end

  defp user_initials(nil), do: "?"
  defp user_initials(%{user: nil}), do: "?"
  defp user_initials(%{user: user}) do
    cond do
      user.first_name && user.last_name ->
        "#{String.first(user.first_name)}#{String.first(user.last_name)}"
      user.email ->
        String.first(user.email) |> String.upcase()
      true ->
        "?"
    end
  end
end
