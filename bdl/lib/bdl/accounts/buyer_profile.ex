defmodule Bdl.Accounts.BuyerProfile do
  use Ash.Resource,
    domain: Bdl.Accounts,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "buyer_profiles"
    repo Bdl.Repo

    references do
      reference :user, on_delete: :delete
    end
  end

  # ── Attributes ────────────────────────────────────────────────────────────
  attributes do
    uuid_primary_key :id

    attribute :bio, :string, allow_nil?: true, public?: true
    attribute :location, :string, allow_nil?: true, public?: true

    # Stored in whole dollars (no cents) for simplicity
    attribute :budget_min, :integer, allow_nil?: true, public?: true
    attribute :budget_max, :integer, allow_nil?: true, public?: true

    # e.g. ["residential", "commercial"]
    attribute :preferred_types, {:array, :string},
      allow_nil?: true,
      default: [],
      public?: true

    attribute :website, :string, allow_nil?: true, public?: true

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
      accept [:bio, :location, :budget_min, :budget_max, :preferred_types, :website, :user_id]

      validate fn changeset, _ ->
        min = Ash.Changeset.get_attribute(changeset, :budget_min)
        max = Ash.Changeset.get_attribute(changeset, :budget_max)

        if min && max && min > max,
          do: {:error, field: :budget_max, message: "must be greater than minimum budget"},
          else: :ok
      end
    end

    update :update do
      accept [:bio, :location, :budget_min, :budget_max, :preferred_types, :website]
      require_atomic? false

      validate fn changeset, _ ->
        min = Ash.Changeset.get_attribute(changeset, :budget_min)
        max = Ash.Changeset.get_attribute(changeset, :budget_max)

        if min && max && min > max,
          do: {:error, field: :budget_max, message: "must be greater than minimum budget"},
          else: :ok
      end
    end

    read :get_by_user do
      argument :user_id, :integer, allow_nil?: false
      filter expr(user_id == ^arg(:user_id))
      get? true
    end
  end
end
