defmodule BdlWeb.Plugs.RememberMe do
  @moduledoc """
  Copies the _bdl_remember persistent cookie into the session as
  "remember_me_token" so LiveAuth can pick it up when the session cookie
  has expired.
  """
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    if get_session(conn, "user_token") do
      conn
    else
      case conn.req_cookies["_bdl_remember"] do
        nil -> conn
        token -> put_session(conn, "remember_me_token", token)
      end
    end
  end
end
