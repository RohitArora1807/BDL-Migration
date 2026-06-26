defmodule Bdl.Repo.Migrations.AddSellerFieldsToProperties do
  use Ecto.Migration

  def change do
    alter table(:properties) do
      add :country, :string
      add :subdivision, :string
      add :preferred_inspection_date, :date
      add :inspection_notes, :text
      add :seller_id, :uuid
    end
  end
end
