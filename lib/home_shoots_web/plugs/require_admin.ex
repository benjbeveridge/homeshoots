defmodule HomeShootsWeb.Plugs.RequireAdmin do
  @moduledoc """
  Plug that ensures the current user has admin role.
  """
  import Plug.Conn
  import Phoenix.Controller

  alias HomeShoots.Accounts.User

  def init(opts), do: opts

  def call(conn, _opts) do
    user = conn.assigns[:current_scope] && conn.assigns[:current_scope].user

    if user && User.admin?(user) do
      conn
    else
      conn
      |> put_flash(:error, "You must be an admin to access this page.")
      |> redirect(to: "/")
      |> halt()
    end
  end
end
