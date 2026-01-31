defmodule HomeShootsWeb.PageController do
  use HomeShootsWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
