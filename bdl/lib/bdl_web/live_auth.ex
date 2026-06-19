defmodule BdlWeb.LiveAuth do
  @moduledoc """
  LiveView on_mount hooks for authentication and role-based authorization.

  Token verification uses AshAuthentication.Jwt — this validates the
  signature AND checks the JTI against the user_tokens table, so a
  revoked token (logout) is rejected immediately.

  IP is taken from the raw peer address only. X-Forwarded-For is
  intentionally ignored — trusting that header without a server-side
  proxy allowlist lets any client spoof their IP and bypass rate
  limiting. If a reverse proxy is added, configure RemoteIp plug at
  the endpoint level with a trusted CIDR list instead.
  """

  import Phoenix.LiveView, only: [redirect: 2, get_connect_info: 2]
  import Phoenix.Component, only: [assign: 3]

  alias Bdl.Accounts.User

  # Loads current_user if session exists; never blocks.
  def on_mount(:mount_current_user, _params, session, socket) do
    socket =
      socket
      |> assign_current_user(session)
      |> assign_remote_ip()

    {:cont, socket}
  end

  # Requires a valid session; redirects to /login if unauthenticated.
  def on_mount(:require_auth, _params, session, socket) do
    socket =
      socket
      |> assign_current_user(session)
      |> assign_remote_ip()

    if socket.assigns.current_user do
      {:cont, socket}
    else
      {:halt, redirect(socket, to: "/login")}
    end
  end

  # Blocks authenticated users from accessing guest pages (login, register).
  def on_mount(:guest_only, _params, session, socket) do
    socket =
      socket
      |> assign_current_user(session)
      |> assign_remote_ip()

    if socket.assigns.current_user do
      {:halt, redirect(socket, to: "/")}
    else
      {:cont, socket}
    end
  end

  # Admin pages — accessible by :admin and :super_admin.
  def on_mount(:require_admin, _params, session, socket) do
    socket =
      socket
      |> assign_current_user(session)
      |> assign_remote_ip()

    case socket.assigns.current_user do
      %{role: role} when role in [:admin, :super_admin] -> {:cont, socket}
      nil -> {:halt, redirect(socket, to: "/login")}
      _ -> {:halt, redirect(socket, to: "/dashboard")}
    end
  end

  # Super-admin-only pages (user management).
  def on_mount(:require_super_admin, _params, session, socket) do
    socket =
      socket
      |> assign_current_user(session)
      |> assign_remote_ip()

    case socket.assigns.current_user do
      %{role: :super_admin} -> {:cont, socket}
      nil -> {:halt, redirect(socket, to: "/login")}
      _ -> {:halt, redirect(socket, to: "/dashboard")}
    end
  end

  # Inspector pages — accessible by :inspector and :super_admin.
  def on_mount(:require_inspector, _params, session, socket) do
    socket =
      socket
      |> assign_current_user(session)
      |> assign_remote_ip()

    case socket.assigns.current_user do
      %{role: role} when role in [:inspector, :super_admin] -> {:cont, socket}
      nil -> {:halt, redirect(socket, to: "/login")}
      _ -> {:halt, redirect(socket, to: "/dashboard")}
    end
  end

  # ── Helpers ───────────────────────────────────────────────────────────────

  defp assign_current_user(socket, session) do
    token = session["user_token"] || session["remember_me_token"]

    user =
      with token when is_binary(token) <- token,
           {:ok, claims, _resource} <- AshAuthentication.Jwt.verify(token, User),
           {:ok, user} <- AshAuthentication.subject_to_user(claims["sub"], User) do
        user
      else
        _ -> nil
      end

    assign(socket, :current_user, user)
  end

  defp assign_remote_ip(socket) do
    ip = peer_to_string(get_connect_info(socket, :peer_data))
    assign(socket, :remote_ip, ip || "unknown")
  end

  defp peer_to_string(%{address: addr}) when is_tuple(addr) do
    addr |> :inet.ntoa() |> to_string()
  end

  defp peer_to_string(_), do: nil
end
