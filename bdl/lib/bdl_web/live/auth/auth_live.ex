defmodule BdlWeb.Auth.AuthLive do
  use BdlWeb, :live_view

  alias Bdl.Accounts.User
  alias Bdl.PendingRegistration
  alias Bdl.RateLimiter

  @impl true
  def mount(_params, _session, socket) do
    {:ok, reset_assigns(socket)}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, reset_assigns(socket)}
  end

  # ── Tab switching ──────────────────────────────────────────────────────────

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    to = if tab == "register", do: ~p"/register", else: ~p"/login"
    {:noreply, push_navigate(socket, to: to)}
  end

  # ── Login: real-time field validation ─────────────────────────────────────

  @impl true
  def handle_event("validate_login", %{"_target" => [field | _]} = params, socket) do
    touched = MapSet.put(socket.assigns.touched, field)
    field_errors = login_field_errors(params, touched)
    errors = Map.merge(field_errors, Map.take(socket.assigns.errors, [:base]))
    {:noreply, assign(socket, touched: touched, errors: errors, login_params: params)}
  end

  # ── Login: submit ──────────────────────────────────────────────────────────

  @impl true
  def handle_event("submit_login", params, socket) do
    all = MapSet.new(["email", "password"])
    field_errors = login_field_errors(params, all)

    if map_size(field_errors) > 0 do
      {:noreply, assign(socket, errors: field_errors, touched: all)}
    else
      case RateLimiter.check_login(socket.assigns.remote_ip) do
        {:error, :rate_limited, retry_after} ->
          {:noreply,
           assign(socket,
             errors: %{
               base:
                 "Too many login attempts. Please wait #{div(retry_after, 60)} minutes before trying again."
             }
           )}

        :ok ->
          do_login(params, socket)
      end
    end
  end

  # ── Register: real-time validation via Ash changeset ──────────────────────

  @impl true
  def handle_event("validate_register", %{"_target" => [field | _]} = params, socket) do
    touched = MapSet.put(socket.assigns.touched, field)
    pw = Map.get(params, "password", "")

    changeset = register_changeset(params)
    errors = ash_field_errors(changeset, touched)

    {:noreply, assign(socket, touched: touched, errors: errors, pw_checks: pw_checks(pw), register_params: params)}
  end

  # ── Register: submit ───────────────────────────────────────────────────────

  @impl true
  def handle_event("submit_register", params, socket) do
    agree_terms = Map.get(params, "agree_terms", "false")
    all = MapSet.new(["first_name", "last_name", "email", "password", "confirm_password"])

    case RateLimiter.check_register(socket.assigns.remote_ip) do
      {:error, :rate_limited, retry_after} ->
        {:noreply,
         assign(socket,
           errors: %{
             base:
               "Too many registration attempts. Please wait #{div(retry_after, 60)} minutes."
           }
         )}

      :ok ->
        do_register(params, all, agree_terms, socket)
    end
  end

  # ── Email verification: submit code ───────────────────────────────────────

  @impl true
  def handle_event("submit_email_verify", %{"code" => code}, socket) do
    email = socket.assigns.pending_email

    case PendingRegistration.verify(email, String.trim(code)) do
      {:ok, params} ->
        socket = assign(socket, submitting: true, errors: %{})

        result =
          Ash.Changeset.for_create(User, :register_with_password, %{
            first_name: params["first_name"],
            last_name: params["last_name"],
            email: email,
            phone: Map.get(params, "phone"),
            password: params["password"],
            confirm_password: params["confirm_password"],
            role: :user
          })
          |> Ash.create()

        case result do
          {:ok, user} ->
            token = user.__metadata__.token
            handoff = Phoenix.Token.sign(BdlWeb.Endpoint, "session_handoff", %{token: token, remember_me: false})
            {:noreply, push_event(socket, "submit_session", %{token: handoff})}

          {:error, %Ash.Error.Invalid{errors: ash_errors}} ->
            msg = Enum.map_join(ash_errors, ". ", &Exception.message/1)
            {:noreply, assign(socket, submitting: false, errors: %{base: msg})}

          {:error, _} ->
            {:noreply, assign(socket, submitting: false, errors: %{base: "Registration failed. Please try again."})}
        end

      {:error, :expired} ->
        {:noreply, assign(socket, errors: %{code: "This code has expired. Please go back and try again."})}

      {:error, :invalid} ->
        {:noreply, assign(socket, errors: %{code: "Incorrect code. Please check your email and try again."})}
    end
  end

  # ── Email verification: resend code ───────────────────────────────────────

  @impl true
  def handle_event("resend_verify_code", _params, socket) do
    email = socket.assigns.pending_email
    params = socket.assigns.register_params

    code = PendingRegistration.store(email, params)

    Bdl.Emails.verify_registration(email, code)
    |> Bdl.Mailer.deliver()

    {:noreply, assign(socket, errors: %{info: "A new code has been sent to #{email}."})}
  end

  # ── Email verification: back to registration form ─────────────────────────

  @impl true
  def handle_event("back_to_register", _params, socket) do
    {:noreply, assign(socket, step: :form, pending_email: nil, errors: %{})}
  end

  # ── Private: auth logic ────────────────────────────────────────────────────

  defp do_login(params, socket) do
    socket = assign(socket, submitting: true, errors: %{})
    remember_me = Map.get(params, "remember_me") == "on"

    result =
      Ash.Query.for_read(User, :sign_in_with_password, %{
        email: params["email"],
        password: params["password"]
      })
      |> Ash.read_one()

    case result do
      {:ok, user} when not is_nil(user) ->
        token = user.__metadata__.token
        handoff = Phoenix.Token.sign(BdlWeb.Endpoint, "session_handoff", %{token: token, remember_me: remember_me})
        {:noreply, push_event(socket, "submit_session", %{token: handoff})}

      {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Changes.InvalidAttribute{message: msg}]}} ->
        {:noreply, assign(socket, submitting: false, errors: %{base: msg})}

      _ ->
        {:noreply,
         assign(socket,
           submitting: false,
           errors: %{base: "Invalid email or password. Please try again."}
         )}
    end
  end

  defp do_register(params, all, agree_terms, socket) do
    changeset = register_changeset(params)
    errors = ash_field_errors(changeset, all)

    errors =
      if agree_terms != "true",
        do: Map.put(errors, :agree_terms, "You must accept the terms of service"),
        else: errors

    if map_size(errors) > 0 do
      pw = Map.get(params, "password", "")
      {:noreply, assign(socket, errors: errors, touched: all, pw_checks: pw_checks(pw))}
    else
      socket = assign(socket, submitting: true, errors: %{})
      email = params["email"]

      code = PendingRegistration.store(email, params)

      Bdl.Emails.verify_registration(email, code)
      |> Bdl.Mailer.deliver()

      {:noreply,
       assign(socket,
         submitting: false,
         step: :verify_email,
         pending_email: email
       )}
    end
  end

  # ── Ash changeset (real-time validation only — does NOT hash password) ─────

  defp register_changeset(params) do
    Ash.Changeset.for_create(User, :register_with_password, %{
      first_name: Map.get(params, "first_name", ""),
      last_name: Map.get(params, "last_name", ""),
      email: Map.get(params, "email", ""),
      phone: Map.get(params, "phone"),
      password: Map.get(params, "password"),
      confirm_password: Map.get(params, "confirm_password")
    })
  end

  # Extract field-level errors from the Ash changeset, filtered to touched fields.
  # Required errors are sorted last so custom validation messages take priority.
  defp ash_field_errors(%{errors: errors}, touched) do
    errors
    |> Enum.sort_by(fn
      %Ash.Error.Changes.Required{} -> 1
      _ -> 0
    end)
    |> Enum.reduce(%{}, fn error, acc ->
      field = Map.get(error, :field)

      if field && MapSet.member?(touched, to_string(field)) do
        Map.put_new(acc, field, ash_error_message(error))
      else
        acc
      end
    end)
  end

  defp ash_error_message(%Ash.Error.Changes.Required{field: field}) do
    label = field |> to_string() |> String.replace("_", " ") |> String.capitalize()
    "#{label} is required"
  end

  defp ash_error_message(%{message: msg}) when is_binary(msg), do: msg
  defp ash_error_message(_), do: "is invalid"

  # ── Login field validation (presence + email format only) ─────────────────

  defp login_field_errors(params, touched) do
    email = Map.get(params, "email", "")
    password = Map.get(params, "password", "")

    %{}
    |> put_if_touched(:email, touched, fn ->
      cond do
        email == "" -> "Email is required"
        not Regex.match?(~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/, email) -> "Enter a valid email address"
        true -> nil
      end
    end)
    |> put_if_touched(:password, touched, fn ->
      if password == "", do: "Password is required", else: nil
    end)
  end

  defp put_if_touched(errors, key, touched, fun) do
    if MapSet.member?(touched, to_string(key)) do
      case fun.() do
        nil -> errors
        msg -> Map.put(errors, key, msg)
      end
    else
      errors
    end
  end

  # ── Password strength checklist (visual feedback, Ash validates on submit) ─

  defp pw_checks(pw) do
    %{
      length: String.length(pw) >= 8,
      upper: Regex.match?(~r/[A-Z]/, pw),
      lower: Regex.match?(~r/[a-z]/, pw),
      number: Regex.match?(~r/[0-9]/, pw),
      special: Regex.match?(~r/[!@#$%^&*]/, pw)
    }
  end

  defp reset_assigns(socket) do
    assign(socket,
      page_no_nav: true,
      errors: %{},
      touched: MapSet.new(),
      pw_checks: %{length: false, upper: false, lower: false, number: false, special: false},
      submitting: false,
      login_params: %{},
      register_params: %{},
      step: :form,
      pending_email: nil
    )
  end
end
