defmodule Bdl.Repo.Migrations.CreatePropertyDrafts do
  use Ecto.Migration

  def change do
    create table(:property_drafts, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :seller_id, references(:users, type: :bigint, on_delete: :delete_all), null: false
      add :current_step, :integer, default: 1, null: false
      add :form_data, :map, default: %{}
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:property_drafts, [:seller_id])
  end
end
