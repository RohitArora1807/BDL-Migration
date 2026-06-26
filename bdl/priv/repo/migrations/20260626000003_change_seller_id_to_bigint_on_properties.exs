defmodule Bdl.Repo.Migrations.ChangeSellerIdToBigintOnProperties do
  use Ecto.Migration

  def up do
    alter table(:properties) do
      remove :seller_id
      add :seller_id, :bigint
    end
  end

  def down do
    alter table(:properties) do
      remove :seller_id
      add :seller_id, :uuid
    end
  end
end
