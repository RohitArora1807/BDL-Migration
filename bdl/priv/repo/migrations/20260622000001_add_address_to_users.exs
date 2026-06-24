defmodule Bdl.Repo.Migrations.AddAddressToUsers do
  use Ecto.Migration

  def up do
    alter table(:users) do
      add :address_line1, :text
      add :address_line2, :text
      add :city, :text
      add :state, :text
      add :zip_code, :text
      add :country, :text, default: "US"
    end
  end

  def down do
    alter table(:users) do
      remove :address_line1
      remove :address_line2
      remove :city
      remove :state
      remove :zip_code
      remove :country
    end
  end
end
