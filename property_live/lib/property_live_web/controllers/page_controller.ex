defmodule PropertyLiveWeb.PageController do
  use PropertyLiveWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
