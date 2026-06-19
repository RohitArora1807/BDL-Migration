defmodule Bdl.Repo.Migrations.CreateBuyerDocuments do
  use Ecto.Migration

  def up do
    create table(:buyer_documents, primary_key: false) do
      add :id, :uuid, null: false, default: fragment("gen_random_uuid()"), primary_key: true
      add :buyer_application_id,
          references(:buyer_applications, type: :uuid, on_delete: :delete_all),
          null: false
      add :document_type, :text, null: false
      add :file_name, :text, null: false
      add :file_path, :text, null: false

      add :inserted_at, :utc_datetime_usec,
        null: false,
        default: fragment("(now() AT TIME ZONE 'utc')")

      add :updated_at, :utc_datetime_usec,
        null: false,
        default: fragment("(now() AT TIME ZONE 'utc')")
    end

    create index(:buyer_documents, [:buyer_application_id])
    create index(:buyer_documents, [:buyer_application_id, :document_type])
  end

  def down do
    drop table(:buyer_documents)
  end
end
