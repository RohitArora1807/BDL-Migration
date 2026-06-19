defmodule BdlWeb.PageController do
  use BdlWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
