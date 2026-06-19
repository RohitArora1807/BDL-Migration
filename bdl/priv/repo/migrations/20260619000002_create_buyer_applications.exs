defmodule Bdl.Repo.Migrations.CreateBuyerApplications do
  use Ecto.Migration

  def up do
    create table(:buyer_applications, primary_key: false) do
      add :id, :uuid, null: false, default: fragment("gen_random_uuid()"), primary_key: true
      add :status, :text, null: false, default: "draft"

      # Step 1: personal
      add :date_of_birth, :text
      add :ssn_last4, :text
      add :address_line1, :text
      add :address_line2, :text
      add :city, :text
      add :state, :text
      add :zip_code, :text
      add :country, :text, default: "US"

      # Step 2: financial
      add :employment_status, :text
      add :employer_name, :text
      add :annual_income, :text
      add :verification_level, :text

      # Admin
      add :reviewer_notes, :text
      add :submitted_at, :utc_datetime
      add :reviewed_at, :utc_datetime

      add :user_id,
          references(:users, type: :bigint, on_delete: :delete_all),
          null: false

      add :inserted_at, :utc_datetime_usec,
        null: false,
        default: fragment("(now() AT TIME ZONE 'utc')")

      add :updated_at, :utc_datetime_usec,
        null: false,
        default: fragment("(now() AT TIME ZONE 'utc')")
    end

    create unique_index(:buyer_applications, [:user_id],
             name: "buyer_applications_unique_user_index"
           )
  end

  def down do
    drop_if_exists unique_index(:buyer_applications, [:user_id],
                     name: "buyer_applications_unique_user_index"
                   )

    drop table(:buyer_applications)
  end
end
