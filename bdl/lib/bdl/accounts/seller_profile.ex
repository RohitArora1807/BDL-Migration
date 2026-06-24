defmodule Bdl.Accounts.SellerProfile do
  use Ash.Resource,
    domain: Bdl.Accounts,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "seller_profiles"
    repo Bdl.Repo

    references do
      reference :user, on_delete: :delete
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :step1_completed, :boolean, default: false, allow_nil?: false, public?: true
    attribute :step2_completed, :boolean, default: false, allow_nil?: false, public?: true

    # not_started | pending_review | approved | rejected
    attribute :profile_status, :string,
      default: "not_started",
      allow_nil?: false,
      public?: true

    # unverified | pending | verified | requires_input
    attribute :identity_verification_status, :string,
      default: "unverified",
      allow_nil?: false,
      public?: true

    attribute :stripe_verification_session_id, :string, allow_nil?: true, public?: true
    attribute :review_notes, :string, allow_nil?: true, public?: true
    attribute :reviewed_at, :utc_datetime, allow_nil?: true, public?: true
    attribute :reviewed_by, :integer, allow_nil?: true, public?: true
    attribute :submitted_at, :utc_datetime, allow_nil?: true, public?: true

    timestamps()
  end

  relationships do
    belongs_to :user, Bdl.Accounts.User,
      attribute_type: :integer,
      allow_nil?: false,
      public?: true
  end

  actions do
    defaults [:read]

    create :create do
      accept [:user_id]
    end

    update :update_step1 do
      require_atomic? false
      accept []
      change fn changeset, _ ->
        Ash.Changeset.change_attribute(changeset, :step1_completed, true)
      end
    end

    update :update_step2 do
      require_atomic? false
      accept [:stripe_verification_session_id, :identity_verification_status]
      change fn changeset, _ ->
        Ash.Changeset.change_attribute(changeset, :step2_completed, true)
      end
    end

    update :submit do
      require_atomic? false
      accept []
      change fn changeset, _ ->
        changeset
        |> Ash.Changeset.change_attribute(:profile_status, "pending_review")
        |> Ash.Changeset.change_attribute(:submitted_at, DateTime.utc_now())
      end
    end

    update :approve do
      require_atomic? false
      accept [:reviewed_by, :review_notes]
      change fn changeset, _ ->
        changeset
        |> Ash.Changeset.change_attribute(:profile_status, "approved")
        |> Ash.Changeset.change_attribute(:reviewed_at, DateTime.utc_now())
      end
    end

    update :reject do
      require_atomic? false
      accept [:reviewed_by, :review_notes]
      change fn changeset, _ ->
        changeset
        |> Ash.Changeset.change_attribute(:profile_status, "rejected")
        |> Ash.Changeset.change_attribute(:reviewed_at, DateTime.utc_now())
      end
    end

    read :get_by_user do
      argument :user_id, :integer, allow_nil?: false
      filter expr(user_id == ^arg(:user_id))
      get? true
    end
  end
end
