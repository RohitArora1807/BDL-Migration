defmodule Bdl.Accounts.User do
  use Ash.Resource,
    domain: Bdl.Accounts,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshAuthentication]

  postgres do
    table "users"
    repo Bdl.Repo
  end

  # ── AshAuthentication ──────────────────────────────────────────────────────
  # password strategy: register_with_password + sign_in_with_password actions
  # Pbkdf2 provider used instead of bcrypt (Windows has no C compiler)
  # confirmation_required? false — we validate confirm_password in LiveView
  # token_resource — DB-backed tokens enable revocation (logout = delete row)
  authentication do
    strategies do
      password :password do
        identity_field :email
        hashed_password_field :password_hash
        hash_provider Bdl.Accounts.Pbkdf2HashProvider
        confirmation_required? false
        register_action_accept [:first_name, :last_name, :phone, :role]
      end
    end

    tokens do
      enabled? true
      token_resource Bdl.Accounts.Token
      require_token_presence_for_authentication? true

      signing_secret fn _resource, _opts ->
        case Application.fetch_env(:bdl, :token_signing_secret) do
          {:ok, secret} -> {:ok, secret}
          :error -> {:error, "token_signing_secret not configured"}
        end
      end
    end
  end

  # ── Attributes ────────────────────────────────────────────────────────────
  attributes do
    integer_primary_key :id

    attribute :first_name, :string, allow_nil?: false, public?: true
    attribute :last_name, :string, allow_nil?: false, public?: true
    attribute :email, :string, allow_nil?: false, public?: true
    attribute :password_hash, :string, allow_nil?: true, sensitive?: true

    attribute :phone, :string, allow_nil?: true, public?: true

    # :user        — newly registered, no bidding access
    # :buyer       — approved buyer, can bid
    # :seller      — approved seller, can list
    # :buyer_seller — dual-role
    # :admin       — platform admin
    # :super_admin — full access incl. user management
    # :inspector   — property inspector
    attribute :role, :atom,
      constraints: [one_of: [:user, :buyer, :seller, :buyer_seller, :admin, :super_admin, :inspector]],
      default: :user,
      public?: true

    # :active  — normal account
    # :suspended — blocked by admin, cannot sign in
    # :pending   — registered but email not yet verified (future use)
    attribute :status, :atom,
      constraints: [one_of: [:active, :suspended, :pending]],
      default: :active,
      allow_nil?: false,
      public?: true

    attribute :avatar_url, :string, allow_nil?: true, public?: true

    attribute :address_line1, :string, allow_nil?: true, public?: true
    attribute :address_line2, :string, allow_nil?: true, public?: true
    attribute :city, :string, allow_nil?: true, public?: true
    attribute :state, :string, allow_nil?: true, public?: true
    attribute :zip_code, :string, allow_nil?: true, public?: true
    attribute :country, :string, allow_nil?: true, public?: true, default: "US"

    timestamps()
  end

  # ── Relationships ─────────────────────────────────────────────────────────
  relationships do
    has_one :buyer_application, Bdl.Accounts.BuyerApplication
  end

  # ── Identities ────────────────────────────────────────────────────────────
  identities do
    identity :unique_email, [:email]
  end

  # ── Actions ───────────────────────────────────────────────────────────────
  actions do
    defaults [:read, :destroy]

    # Extend AshAuthentication's generated register_with_password with our
    # business-level validations. Ash merges this with what the extension adds
    # (password hashing change, password argument, etc.).
    create :register_with_password do
      accept [:email, :first_name, :last_name, :phone, :role]
      argument :password, :string, allow_nil?: false, sensitive?: true
      argument :confirm_password, :string, allow_nil?: false, sensitive?: true

      change AshAuthentication.Strategy.Password.HashPasswordChange
      change AshAuthentication.GenerateTokenChange

      # ── Presence (allow_nil?: false already covers blank via Ash "" → nil cast)

      # ── Length
      validate string_length(:first_name, min: 2),
        message: "First name must be at least 2 characters"

      validate string_length(:last_name, min: 2),
        message: "Last name must be at least 2 characters"

      # ── Phone format (optional, validated only when present)
      validate fn changeset, _ ->
        case Ash.Changeset.get_attribute(changeset, :phone) do
          nil -> :ok
          "" -> :ok
          phone ->
            if Regex.match?(~r/^\+?[0-9\s\-().]{7,20}$/, phone),
              do: :ok,
              else: {:error, field: :phone, message: "Enter a valid phone number"}
        end
      end

      # ── Email format
      validate match(:email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/),
        message: "Must be a valid email address"

      # ── Password strength
      validate fn changeset, _ -> validate_password_strength(changeset) end

      # ── Confirm password
      validate fn changeset, _ ->
        password = Ash.Changeset.get_argument(changeset, :password)
        confirm = Ash.Changeset.get_argument(changeset, :confirm_password)

        if is_nil(password) or is_nil(confirm) or password == confirm,
          do: :ok,
          else: {:error, field: :confirm_password, message: "Passwords do not match"}
      end
    end

    # Extend sign_in_with_password to block suspended/pending accounts before
    # a token is issued. AshAuthentication handles the password verify + timing
    # safety; we layer the status check on top.
    read :sign_in_with_password do
      argument :email, :string, allow_nil?: false
      argument :password, :string, allow_nil?: false, sensitive?: true

      prepare AshAuthentication.Strategy.Password.SignInPreparation

      prepare fn query, _context ->
        Ash.Query.after_action(query, fn _query, users ->
          case users do
            [%{status: :active} = user] ->
              {:ok, [user]}

            [%{status: status}] ->
              msg =
                case status do
                  :suspended -> "Your account has been suspended. Please contact support."
                  :pending -> "Please verify your email address before signing in."
                  _ -> "Account is not active."
                end

              {:error,
               Ash.Error.Invalid.exception(
                 errors: [
                   Ash.Error.Changes.InvalidAttribute.exception(
                     field: :base,
                     message: msg
                   )
                 ]
               )}

            other ->
              {:ok, other}
          end
        end)
      end
    end

    read :inspectors do
      filter expr(role == :inspector)
    end

    # Kept for internal use (admin lookups, etc.)
    read :get_by_email do
      argument :email, :string, allow_nil?: false
      filter expr(email == ^arg(:email))
      get? true
    end

    update :update_role do
      accept [:role]
      require_atomic? false
    end

    update :update_address do
      require_atomic? false
      accept [:address_line1, :address_line2, :city, :state, :zip_code, :country]
    end

    update :reset_password do
      require_atomic? false
      accept []
      argument :password, :string, allow_nil?: false, sensitive?: true

      validate fn changeset, _ -> validate_password_strength(changeset) end

      change fn changeset, _ ->
        password = Ash.Changeset.get_argument(changeset, :password)
        {:ok, hash} = Bdl.Accounts.Pbkdf2HashProvider.hash(password)
        Ash.Changeset.change_attribute(changeset, :password_hash, hash)
      end
    end
  end

  # ── Shared validations ────────────────────────────────────────────────────

  defp validate_password_strength(changeset) do
    case Ash.Changeset.get_argument(changeset, :password) do
      nil ->
        :ok

      pw ->
        failed =
          [
            {String.length(pw) >= 8, "must be at least 8 characters"},
            {Regex.match?(~r/[A-Z]/, pw), "must contain an uppercase letter"},
            {Regex.match?(~r/[a-z]/, pw), "must contain a lowercase letter"},
            {Regex.match?(~r/[0-9]/, pw), "must contain a number"},
            {Regex.match?(~r/[!@#$%^&*]/, pw), "must contain a special character (!@#$%^&*)"}
          ]
          |> Enum.reject(&elem(&1, 0))
          |> Enum.map(&elem(&1, 1))

        if failed == [],
          do: :ok,
          else: {:error, field: :password, message: Enum.join(failed, ", ")}
    end
  end
end
