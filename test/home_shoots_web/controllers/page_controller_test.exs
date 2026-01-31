defmodule HomeShootsWeb.PageControllerTest do
  use HomeShootsWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "HomeShoots"
  end
end
