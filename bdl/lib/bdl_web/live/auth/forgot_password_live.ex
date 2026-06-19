defmodule BdlWeb.Auth.ForgotPasswordLive do
  use BdlWeb, :live_view

  alias Bdl.Accounts
  alias Bdl.Accounts.User
  alias Bdl.PasswordReset
  alias Bdl.RateLimiter

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       page_title: "Reset Password — BidLightning",
       page_no_nav: true,
       step: :email,
       email: "",
       params: %{},
       errors: %{},
       submitting: false,
       success: false,
       pw_checks: %{length: false, upper: false, lower: false, number: false, special: false}
     )}
  end

  # ── Step 1: Email form ─────────────────────────────────────────────────────

  @impl true
  def handle_event("validate_email", %{"email" => email}, socket) do
    errors =
      cond do
        email == "" -> %{}
        not valid_email?(email) -> %{email: "Must be a valid email address"}
        true -> %{}
      end

    {:noreply, assign(socket, params: %{"email" => email}, errors: errors)}
  end

  @impl true
  def handle_event("submit_email", params, socket) do
    email = params |> Map.get("email", "") |> String.trim()

    cond do
      email == "" ->
        {:noreply, assign(socket, errors: %{email: "Email is required"})}

      not valid_email?(email) ->
        {:noreply, assign(socket, errors: %{email: "Must be a valid email address"})}

      true ->
        case RateLimiter.check_password_reset(email) do
          {:error, :rate_limited, retry_after} ->
            {:noreply,
             assign(socket,
               errors: %{email: "Too many reset attempts. Please wait #{div(retry_after, 60)} minutes."}
             )}

          :ok ->
            socket = assign(socket, submitting: true)

            case Ash.read_one(Ash.Query.for_read(User, :get_by_email, %{email: email}), domain: Bdl.Accounts) do
              {:ok, %User{}} -> PasswordReset.create(email)
              _ -> :ok
            end

            {:noreply, assign(socket, submitting: false, step: :code, email: email, params: %{}, errors: %{})}
        end
    end
  end

  # ── Step 2: Code + new password form ──────────────────────────────────────

  @impl true
  def handle_event("validate_code", params, socket) do
    pw = params["new_password"] || ""

    checks = %{
      length: String.length(pw) >= 8,
      upper: Regex.match?(~r/[A-Z]/, pw),
      lower: Regex.match?(~r/[a-z]/, pw),
      number: Regex.match?(~r/[0-9]/, pw),
      special: Regex.match?(~r/[!@#$%^&*]/, pw)
    }

    {:noreply, assign(socket, params: params, pw_checks: checks)}
  end

  @impl true
  def handle_event("submit_reset", params, socket) do
    code = String.trim(params["code"] || "")
    new_password = params["new_password"] || ""
    confirm_password = params["confirm_password"] || ""
    email = socket.assigns.email

    errors = validate_reset_params(code, new_password, confirm_password)

    if map_size(errors) > 0 do
      {:noreply, assign(socket, errors: errors)}
    else
      case PasswordReset.verify(email, code) do
        :ok ->
          socket = assign(socket, submitting: true)
          query = Ash.Query.for_read(User, :get_by_email, %{email: email})

          with {:ok, %User{} = user} <- Ash.read_one(query, domain: Accounts, authorize?: false),
               changeset <- Ash.Changeset.for_update(user, :reset_password, %{password: new_password}),
               {:ok, _} <- Ash.update(changeset, domain: Accounts, authorize?: false) do
            {:noreply, assign(socket, submitting: false, success: true)}
          else
            err ->
              Logger.error("[PasswordReset] update failed: #{inspect(err)}")
              {:noreply, assign(socket, submitting: false, errors: %{base: "Failed to update password. Please try again."})}
          end

        {:error, :expired} ->
          {:noreply,
           assign(socket, errors: %{code: "This code has expired. Please request a new one."})}

        {:error, :invalid} ->
          {:noreply, assign(socket, errors: %{code: "Invalid code. Please check and try again."})}
      end
    end
  end

  @impl true
  def handle_event("use_different_email", _params, socket) do
    {:noreply,
     assign(socket,
       step: :email,
       email: "",
       params: %{},
       errors: %{},
       success: false,
       pw_checks: %{length: false, upper: false, lower: false, number: false, special: false}
     )}
  end

  # ── Helpers ────────────────────────────────────────────────────────────────

  defp validate_reset_params(code, new_password, confirm_password) do
    %{}
    |> put_if(:code, code == "", "Reset code is required")
    |> put_if(:code, code != "" and String.length(code) != 6, "Code must be exactly 6 digits")
    |> put_if(:new_password, new_password == "", "New password is required")
    |> put_if(
      :new_password,
      new_password != "" and not strong_password?(new_password),
      "Password does not meet all requirements"
    )
    |> put_if(:confirm_password, confirm_password == "", "Please confirm your new password")
    |> put_if(
      :confirm_password,
      confirm_password != "" and new_password != confirm_password,
      "Passwords do not match"
    )
  end

  defp put_if(map, _key, false, _msg), do: map
  defp put_if(map, key, true, msg), do: Map.put_new(map, key, msg)

  defp strong_password?(pw) do
    String.length(pw) >= 8 and
      Regex.match?(~r/[A-Z]/, pw) and
      Regex.match?(~r/[a-z]/, pw) and
      Regex.match?(~r/[0-9]/, pw) and
      Regex.match?(~r/[!@#$%^&*]/, pw)
  end

  defp valid_email?(email), do: Regex.match?(~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/, email)
end
