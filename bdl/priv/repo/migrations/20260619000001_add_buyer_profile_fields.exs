defmodule Bdl.Repo.Migrations.AddBuyerProfileFields do
  use Ecto.Migration

  def up do
    alter table(:buyer_profiles) do
      add :bio, :text
      add :location, :text
      add :budget_min, :integer
      add :budget_max, :integer
      add :preferred_types, {:array, :text}, default: []
      add :website, :text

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

    create unique_index(:buyer_profiles, [:user_id],
             name: "buyer_profiles_unique_user_index"
           )
  end

  def down do
    drop_if_exists unique_index(:buyer_profiles, [:user_id],
                     name: "buyer_profiles_unique_user_index"
                   )

    alter table(:buyer_profiles) do
      remove :updated_at
      remove :inserted_at
      remove :user_id
      remove :website
      remove :preferred_types
      remove :budget_max
      remove :budget_min
      remove :location
      remove :bio
    end
  end
end
