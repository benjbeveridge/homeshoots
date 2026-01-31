defmodule HomeShootsWeb.UserLiveAuth do
  @moduledoc """
  Provides on_mount hooks for LiveViews to handle user authentication
  and company context in a multi-tenant environment.
  """

  import Phoenix.Component
  import Phoenix.LiveView

  alias HomeShoots.Accounts
  alias HomeShoots.Accounts.Scope

  @doc """
  Assigns the current_scope to the socket based on the session.
  Also handles company context from the URI host.

  ## Mount Hooks

  - `:default` - Assigns current scope (user + company)
  - `:ensure_authenticated` - Requires logged-in user
  - `:ensure_admin` - Requires admin role
  - `:ensure_photographer` - Requires photographer role
  - `:ensure_company_context` - Requires valid company subdomain
  - `:ensure_user_company_match` - Requires user belongs to subdomain's company
  """
  def on_mount(hook, params, session, socket)

  def on_mount(:default, _params, session, socket) do
    socket = assign_current_scope(socket, session)
    {:cont, socket}
  end

  def on_mount(:ensure_authenticated, _params, session, socket) do
    socket = assign_current_scope(socket, session)

    if Scope.authenticated?(socket.assigns.current_scope) do
      {:cont, socket}
    else
      socket =
        socket
        |> put_flash(:error, "You must log in to access this page.")
        |> redirect(to: "/users/log-in")

      {:halt, socket}
    end
  end

  def on_mount(:ensure_admin, _params, session, socket) do
    socket = assign_current_scope(socket, session)

    if Scope.admin?(socket.assigns.current_scope) do
      {:cont, socket}
    else
      socket =
        socket
        |> put_flash(:error, "You must be an admin to access this page.")
        |> redirect(to: "/")

      {:halt, socket}
    end
  end

  def on_mount(:ensure_photographer, _params, session, socket) do
    socket = assign_current_scope(socket, session)

    if Scope.photographer?(socket.assigns.current_scope) do
      {:cont, socket}
    else
      socket =
        socket
        |> put_flash(:error, "You must be a photographer to access this page.")
        |> redirect(to: "/")

      {:halt, socket}
    end
  end

  def on_mount(:ensure_company_context, _params, session, socket) do
    socket = assign_current_scope(socket, session)

    if Scope.has_company?(socket.assigns.current_scope) do
      {:cont, socket}
    else
      socket =
        socket
        |> put_flash(:error, "Invalid company. Please check the URL.")
        |> redirect(to: "/")

      {:halt, socket}
    end
  end

  def on_mount(:ensure_user_company_match, _params, session, socket) do
    socket = assign_current_scope(socket, session)
    scope = socket.assigns.current_scope

    cond do
      !Scope.has_company?(scope) ->
        socket =
          socket
          |> put_flash(:error, "Invalid company. Please check the URL.")
          |> redirect(to: "/")

        {:halt, socket}

      !Scope.authenticated?(scope) ->
        socket =
          socket
          |> put_flash(:error, "You must log in to access this page.")
          |> redirect(to: "/users/log-in")

        {:halt, socket}

      scope.user.company_id != scope.company.id ->
        socket =
          socket
          |> put_flash(:error, "You don't have access to this company.")
          |> redirect(to: "/")

        {:halt, socket}

      true ->
        {:cont, socket}
    end
  end

  defp assign_current_scope(socket, session) do
    # Get company from the socket's host (subdomain)
    company = get_company_from_socket(socket)

    case session["user_token"] do
      nil ->
        socket
        |> assign(:current_scope, Scope.for_company(company))
        |> assign(:current_company, company)

      token ->
        case Accounts.get_user_by_session_token(token, preload: [:company]) do
          {user, _token_inserted_at} ->
            scope = build_scope_for_user(user, company)

            socket
            |> assign(:current_scope, scope)
            |> assign(:current_company, company)

          nil ->
            socket
            |> assign(:current_scope, Scope.for_company(company))
            |> assign(:current_company, company)
        end
    end
  end

  # Build scope ensuring user belongs to the subdomain's company
  defp build_scope_for_user(user, nil) do
    # No subdomain specified, use user's company
    Scope.for_user(user)
  end

  defp build_scope_for_user(user, company) do
    if user.company_id == company.id do
      # User belongs to this company subdomain
      Scope.for_user(%{user | company: company})
    else
      # User doesn't belong to this subdomain's company
      # Return scope with nil user but preserve company context
      Scope.for_company(company)
    end
  end

  defp get_company_from_socket(socket) do
    # In LiveView, we can get the host from the URI
    case socket.host_uri do
      %URI{host: host} when is_binary(host) ->
        case HomeShootsWeb.UserAuth.extract_subdomain(host) do
          nil -> nil
          subdomain -> Accounts.get_company_by_subdomain(subdomain)
        end

      _ ->
        nil
    end
  end
end
