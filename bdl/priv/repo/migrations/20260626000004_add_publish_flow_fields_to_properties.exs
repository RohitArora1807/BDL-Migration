defmodule Bdl.Repo.Migrations.AddPublishFlowFieldsToProperties do
  use Ecto.Migration

  def up do
    alter table(:properties) do
      add :inspector_id, :bigint
      add :admin_notes, :text
    end
  end

  def down do
    alter table(:properties) do
      remove :inspector_id
      remove :admin_notes
    end
  end
end
