defmodule Bdl.Repo.Migrations.UpdateSellerProfiles do
  use Ecto.Migration

  def up do
    alter table(:seller_profiles) do
      add :user_id,
          references(:users, type: :bigint, on_delete: :delete_all),
          null: false

      add :step1_completed, :boolean, default: false, null: false
      add :step2_completed, :boolean, default: false, null: false

      add :profile_status, :text, default: "not_started", null: false
      add :identity_verification_status, :text, default: "unverified", null: false

      add :stripe_verification_session_id, :text
      add :review_notes, :text
      add :reviewed_at, :utc_datetime
      add :reviewed_by, :bigint
      add :submitted_at, :utc_datetime

      add :inserted_at, :utc_datetime_usec,
        null: false,
        default: fragment("(now() AT TIME ZONE 'utc')")

      add :updated_at, :utc_datetime_usec,
        null: false,
        default: fragment("(now() AT TIME ZONE 'utc')")
    end

    create unique_index(:seller_profiles, [:user_id],
             name: "seller_profiles_unique_user_index"
           )
  end

  def down do
    drop_if_exists unique_index(:seller_profiles, [:user_id],
                     name: "seller_profiles_unique_user_index"
                   )

    alter table(:seller_profiles) do
      remove :user_id
      remove :step1_completed
      remove :step2_completed
      remove :profile_status
      remove :identity_verification_status
      remove :stripe_verification_session_id
      remove :review_notes
      remove :reviewed_at
      remove :reviewed_by
      remove :submitted_at
      remove :inserted_at
      remove :updated_at
    end
  end
end
