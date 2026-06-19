defmodule BdlWeb.SessionController do
  use BdlWeb, :controller

  # POST /auth/session
  # AuthLive generates a 30-second Phoenix.Token wrapping the AshAuthentication
  # JWT. We verify the handoff here and write the JWT to the encrypted session
  # cookie. This indirection is necessary because LiveView sockets cannot write
  # to the session directly.
  def create(conn, %{"t" => handoff_token}) do
    case Phoenix.Token.verify(BdlWeb.Endpoint, "session_handoff", handoff_token, max_age: 30) do
      {:ok, %{token: token, remember_me: true}} ->
        conn
        |> put_session(:user_token, token)
        |> configure_session(renew: true)
        |> put_resp_cookie("_bdl_remember", token,
            max_age: 60 * 60 * 24 * 30,
            http_only: true,
            secure: Application.get_env(:bdl, :env) == :prod,
            same_site: "Lax"
          )
        |> redirect(to: "/")

      {:ok, %{token: token}} ->
        conn
        |> put_session(:user_token, token)
        |> configure_session(renew: true)
        |> redirect(to: "/")

      {:error, :expired} ->
        conn
        |> delete_resp_cookie("_bdl_remember")
        |> put_flash(:error, "Login link expired. Please try again.")
        |> redirect(to: "/login")

      {:error, _} ->
        conn
        |> delete_resp_cookie("_bdl_remember")
        |> put_flash(:error, "Invalid session. Please log in again.")
        |> redirect(to: "/login")
    end
  end

  def create(conn, _params) do
    redirect(conn, to: "/login")
  end

  # DELETE /auth/session
  # Revokes the JWT in user_tokens so it cannot be replayed after logout,
  # then clears the session and remember-me cookies.
  def delete(conn, _params) do
    token = get_session(conn, "user_token") || conn.req_cookies["_bdl_remember"]
    revoke_token(token)

    conn
    |> clear_session()
    |> delete_resp_cookie("_bdl_remember")
    |> redirect(to: "/")
  end

  # Peek the JWT payload (no signature verification needed — we just want the
  # JTI to locate the DB row) and destroy it. Errors are swallowed so a
  # revocation failure never blocks the user from logging out.
  defp revoke_token(nil), do: :ok

  defp revoke_token(token) do
    with %JOSE.JWT{fields: %{"jti" => jti}} <- JOSE.JWT.peek_payload(token),
         {:ok, record} when not is_nil(record) <-
           Ash.get(Bdl.Accounts.Token, jti, authorize?: false) do
      Ash.destroy(record, authorize?: false)
    else
      _ -> :ok
    end
  end
end
