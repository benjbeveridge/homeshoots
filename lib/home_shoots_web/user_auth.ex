defmodule HomeShootsWeb.UserAuth do
  use HomeShootsWeb, :verified_routes

  import Plug.Conn
  import Phoenix.Controller

  alias HomeShoots.Accounts
  alias HomeShoots.Accounts.Scope

  # Make the remember me cookie valid for 14 days. This should match
  # the session validity setting in UserToken.
  @max_cookie_age_in_days 14
  @remember_me_cookie "_home_shoots_web_user_remember_me"
  @remember_me_options [
    sign: true,
    max_age: @max_cookie_age_in_days * 24 * 60 * 60,
    same_site: "Lax"
  ]

  # How old the session token should be before a new one is issued. When a request is made
  # with a session token older than this value, then a new session token will be created
  # and the session and remember-me cookies (if set) will be updated with the new token.
  # Lowering this value will result in more tokens being created by active users. Increasing
  # it will result in less time before a session token expires for a user to get issued a new
  # token. This can be set to a value greater than `@max_cookie_age_in_days` to disable
  # the reissuing of tokens completely.
  @session_reissue_age_in_days 7

  @doc """
  Logs the user in.

  Redirects to the session's `:user_return_to` path
  or falls back to the `signed_in_path/1`.
  """
  def log_in_user(conn, user, params \\ %{}) do
    user_return_to = get_session(conn, :user_return_to)

    conn
    |> create_or_extend_session(user, params)
    |> redirect(to: user_return_to || signed_in_path(user))
  end

  @doc """
  Logs the user out.

  It clears all session data for safety. See renew_session.
  """
  def log_out_user(conn) do
    user_token = get_session(conn, :user_token)
    user_token && Accounts.delete_user_session_token(user_token)

    if live_socket_id = get_session(conn, :live_socket_id) do
      HomeShootsWeb.Endpoint.broadcast(live_socket_id, "disconnect", %{})
    end

    conn
    |> renew_session(nil)
    |> delete_resp_cookie(@remember_me_cookie)
    |> redirect(to: ~p"/")
  end

  @doc """
  Authenticates the user by looking into the session and remember me token.

  Also extracts company context from the subdomain and verifies the user
  belongs to that company.

  Will reissue the session token if it is older than the configured age.
  """
  def fetch_current_scope_for_user(conn, _opts) do
    company = get_company_from_subdomain(conn)

    with {token, conn} <- ensure_user_token(conn),
         {user, token_inserted_at} <- Accounts.get_user_by_session_token(token, preload: [:company]) do
      # Verify user belongs to the subdomain's company (if subdomain specified)
      scope = build_scope_for_user(user, company)

      conn
      |> assign(:current_scope, scope)
      |> assign(:current_company, company)
      |> maybe_reissue_user_session_token(user, token_inserted_at)
    else
      nil ->
        # No authenticated user, but may still have company context from subdomain
        conn
        |> assign(:current_scope, Scope.for_company(company))
        |> assign(:current_company, company)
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

  @doc """
  Extracts the company from the request subdomain.
  """
  def get_company_from_subdomain(conn) do
    case extract_subdomain(conn.host) do
      nil -> nil
      subdomain -> Accounts.get_company_by_subdomain(subdomain)
    end
  end

  @doc """
  Extracts the subdomain from a host string.

  Returns nil for localhost, www, app, or if no subdomain is present.
  """
  def extract_subdomain(host) do
    # Handle localhost:port format
    host = host |> String.split(":") |> List.first()

    case String.split(host, ".") do
      # acme.homeshoots.com -> "acme"
      [sub | rest] when length(rest) >= 2 and sub not in ~w(www app localhost) ->
        sub

      # acme.localhost or acme.homeshoots.local for development
      [sub, _] when sub not in ~w(www app localhost) ->
        sub

      _ ->
        nil
    end
  end

  defp ensure_user_token(conn) do
    if token = get_session(conn, :user_token) do
      {token, conn}
    else
      conn = fetch_cookies(conn, signed: [@remember_me_cookie])

      if token = conn.cookies[@remember_me_cookie] do
        {token, conn |> put_token_in_session(token) |> put_session(:user_remember_me, true)}
      else
        nil
      end
    end
  end

  # Reissue the session token if it is older than the configured reissue age.
  defp maybe_reissue_user_session_token(conn, user, token_inserted_at) do
    token_age = DateTime.diff(DateTime.utc_now(:second), token_inserted_at, :day)

    if token_age >= @session_reissue_age_in_days do
      create_or_extend_session(conn, user, %{})
    else
      conn
    end
  end

  # This function is the one responsible for creating session tokens
  # and storing them safely in the session and cookies. It may be called
  # either when logging in, during sudo mode, or to renew a session which
  # will soon expire.
  #
  # When the session is created, rather than extended, the renew_session
  # function will clear the session to avoid fixation attacks. See the
  # renew_session function to customize this behaviour.
  defp create_or_extend_session(conn, user, params) do
    token = Accounts.generate_user_session_token(user)
    remember_me = get_session(conn, :user_remember_me)

    conn
    |> renew_session(user)
    |> put_token_in_session(token)
    |> maybe_write_remember_me_cookie(token, params, remember_me)
  end

  # Do not renew session if the user is already logged in
  # to prevent CSRF errors or data being lost in tabs that are still open
  defp renew_session(conn, user) when conn.assigns.current_scope.user.id == user.id do
    conn
  end

  # This function renews the session ID and erases the whole
  # session to avoid fixation attacks. If there is any data
  # in the session you may want to preserve after log in/log out,
  # you must explicitly fetch the session data before clearing
  # and then immediately set it after clearing, for example:
  #
  #     defp renew_session(conn, _user) do
  #       delete_csrf_token()
  #       preferred_locale = get_session(conn, :preferred_locale)
  #
  #       conn
  #       |> configure_session(renew: true)
  #       |> clear_session()
  #       |> put_session(:preferred_locale, preferred_locale)
  #     end
  #
  defp renew_session(conn, _user) do
    delete_csrf_token()

    conn
    |> configure_session(renew: true)
    |> clear_session()
  end

  defp maybe_write_remember_me_cookie(conn, token, %{"remember_me" => "true"}, _),
    do: write_remember_me_cookie(conn, token)

  defp maybe_write_remember_me_cookie(conn, token, _params, true),
    do: write_remember_me_cookie(conn, token)

  defp maybe_write_remember_me_cookie(conn, _token, _params, _), do: conn

  defp write_remember_me_cookie(conn, token) do
    conn
    |> put_session(:user_remember_me, true)
    |> put_resp_cookie(@remember_me_cookie, token, @remember_me_options)
  end

  defp put_token_in_session(conn, token) do
    put_session(conn, :user_token, token)
  end

  @doc """
  Plug for routes that require sudo mode.
  """
  def require_sudo_mode(conn, _opts) do
    if Accounts.sudo_mode?(conn.assigns.current_scope.user, -10) do
      conn
    else
      conn
      |> put_flash(:error, "You must re-authenticate to access this page.")
      |> maybe_store_return_to()
      |> redirect(to: ~p"/users/log-in")
      |> halt()
    end
  end

  @doc """
  Plug for routes that require the user to not be authenticated.
  """
  def redirect_if_user_is_authenticated(conn, _opts) do
    if conn.assigns.current_scope && conn.assigns.current_scope.user do
      conn
      |> redirect(to: signed_in_path(conn.assigns.current_scope.user))
      |> halt()
    else
      conn
    end
  end

  defp signed_in_path(%{role: role}) when role in ["owner", "admin"], do: ~p"/admin"
  defp signed_in_path(%{role: "photographer"}), do: ~p"/photographer"
  defp signed_in_path(_user), do: ~p"/dashboard"

  @doc """
  Plug for routes that require the user to be authenticated.
  """
  def require_authenticated_user(conn, _opts) do
    if conn.assigns.current_scope && conn.assigns.current_scope.user do
      conn
    else
      conn
      |> put_flash(:error, "You must log in to access this page.")
      |> maybe_store_return_to()
      |> redirect(to: ~p"/users/log-in")
      |> halt()
    end
  end

  @doc """
  Plug for routes that require company context.

  Ensures that a company has been resolved from the subdomain.
  """
  def require_company_context(conn, _opts) do
    if Scope.has_company?(conn.assigns.current_scope) do
      conn
    else
      conn
      |> put_flash(:error, "Invalid company. Please check the URL.")
      |> redirect(to: ~p"/")
      |> halt()
    end
  end

  @doc """
  Plug for routes that require the user to belong to the subdomain's company.

  This is stricter than require_company_context - it ensures both:
  1. A company was resolved from the subdomain
  2. The authenticated user belongs to that company
  """
  def require_user_company_match(conn, _opts) do
    scope = conn.assigns.current_scope

    cond do
      !Scope.has_company?(scope) ->
        conn
        |> put_flash(:error, "Invalid company. Please check the URL.")
        |> redirect(to: ~p"/")
        |> halt()

      !Scope.authenticated?(scope) ->
        conn
        |> put_flash(:error, "You must log in to access this page.")
        |> maybe_store_return_to()
        |> redirect(to: ~p"/users/log-in")
        |> halt()

      scope.user.company_id != scope.company.id ->
        conn
        |> put_flash(:error, "You don't have access to this company.")
        |> redirect(to: ~p"/")
        |> halt()

      true ->
        conn
    end
  end

  defp maybe_store_return_to(%{method: "GET"} = conn) do
    put_session(conn, :user_return_to, current_path(conn))
  end

  defp maybe_store_return_to(conn), do: conn
end
