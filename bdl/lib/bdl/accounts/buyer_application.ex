defmodule Bdl.Accounts.BuyerApplication do
  use Ash.Resource,
    domain: Bdl.Accounts,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "buyer_applications"
    repo Bdl.Repo

    references do
      reference :user, on_delete: :delete
    end
  end

  # ── Attributes ────────────────────────────────────────────────────────────
  attributes do
    uuid_primary_key :id

    # Status flow: :draft → :pending_review → :approved | :rejected
    attribute :status, :atom,
      constraints: [one_of: [:draft, :pending_review, :approved, :rejected]],
      default: :draft,
      allow_nil?: false,
      public?: true

    # Step 1: Personal information
    attribute :date_of_birth, :string, allow_nil?: true, public?: true
    attribute :ssn_last4, :string, allow_nil?: true, sensitive?: true, public?: true
    attribute :address_line1, :string, allow_nil?: true, public?: true
    attribute :address_line2, :string, allow_nil?: true, public?: true
    attribute :city, :string, allow_nil?: true, public?: true
    attribute :state, :string, allow_nil?: true, public?: true
    attribute :zip_code, :string, allow_nil?: true, public?: true
    attribute :country, :string, default: "US", allow_nil?: true, public?: true

    # Step 2: Financial information
    attribute :employment_status, :string, allow_nil?: true, public?: true
    attribute :employer_name, :string, allow_nil?: true, public?: true
    attribute :annual_income, :string, allow_nil?: true, public?: true
    attribute :verification_level, :string, allow_nil?: true, public?: true

    # Admin review
    attribute :reviewer_notes, :string, allow_nil?: true, public?: true
    attribute :submitted_at, :utc_datetime, allow_nil?: true, public?: true
    attribute :reviewed_at, :utc_datetime, allow_nil?: true, public?: true

    # Step 2: Stripe Identity verification
    attribute :stripe_verification_session_id, :string, allow_nil?: true, public?: true
    attribute :stripe_verification_status, :atom,
      constraints: [one_of: [:unverified, :pending, :verified, :failed]],
      default: :unverified,
      allow_nil?: false,
      public?: true

    # Step 4: Stripe payment method
    attribute :stripe_payment_method_id, :string, allow_nil?: true, public?: true
    attribute :card_brand, :string, allow_nil?: true, public?: true
    attribute :card_last4, :string, allow_nil?: true, public?: true

    timestamps()
  end

  # ── Relationships ─────────────────────────────────────────────────────────
  relationships do
    belongs_to :user, Bdl.Accounts.User,
      allow_nil?: false,
      public?: true,
      attribute_type: :integer
  end

  # ── Identities ────────────────────────────────────────────────────────────
  identities do
    identity :unique_user, [:user_id]
  end

  # ── Actions ───────────────────────────────────────────────────────────────
  actions do
    defaults [:read, :destroy]

    create :create do
      accept [
        :date_of_birth, :ssn_last4, :address_line1, :address_line2,
        :city, :state, :zip_code, :country,
        :employment_status, :employer_name, :annual_income, :verification_level,
        :stripe_verification_session_id, :stripe_verification_status,
        :stripe_payment_method_id, :card_brand, :card_last4,
        :user_id
      ]
    end

    update :update_step1 do
      accept [:date_of_birth, :ssn_last4, :address_line1, :address_line2, :city, :state, :zip_code, :country]
      require_atomic? false
    end

    update :update_step2 do
      accept [:stripe_verification_session_id, :stripe_verification_status]
      require_atomic? false
    end

    update :update_step3 do
      accept [:employment_status, :employer_name, :annual_income, :verification_level]
      require_atomic? false
    end

    update :update_step4 do
      accept [:stripe_payment_method_id, :card_brand, :card_last4]
      require_atomic? false
    end

    update :submit do
      accept []
      require_atomic? false

      change fn changeset, _ ->
        changeset
        |> Ash.Changeset.change_attribute(:status, :pending_review)
        |> Ash.Changeset.change_attribute(:submitted_at, DateTime.utc_now())
      end
    end

    update :approve do
      accept [:reviewer_notes]
      require_atomic? false

      change fn changeset, _ ->
        changeset
        |> Ash.Changeset.change_attribute(:status, :approved)
        |> Ash.Changeset.change_attribute(:reviewed_at, DateTime.utc_now())
      end
    end

    update :reject do
      accept [:reviewer_notes]
      require_atomic? false

      change fn changeset, _ ->
        changeset
        |> Ash.Changeset.change_attribute(:status, :rejected)
        |> Ash.Changeset.change_attribute(:reviewed_at, DateTime.utc_now())
      end
    end

    read :get_by_user do
      argument :user_id, :integer, allow_nil?: false
      filter expr(user_id == ^arg(:user_id))
      get? true
    end

    read :pending do
      filter expr(status == :pending_review)
    end
  end
end
