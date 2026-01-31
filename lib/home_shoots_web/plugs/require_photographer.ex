defmodule HomeShootsWeb.Plugs.RequirePhotographer do
  @moduledoc """
  Plug that ensures the current user has photographer role.
  """
  import Plug.Conn
  import Phoenix.Controller

  alias HomeShoots.Accounts.User

  def init(opts), do: opts

  def call(conn, _opts) do
    user = conn.assigns[:current_scope] && conn.assigns[:current_scope].user

    if user && User.photographer?(user) do
      conn
    else
      conn
      |> put_flash(:error, "You must be a photographer to access this page.")
      |> redirect(to: "/")
      |> halt()
    end
  end
end
