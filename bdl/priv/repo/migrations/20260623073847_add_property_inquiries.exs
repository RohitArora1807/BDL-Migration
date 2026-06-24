defmodule Bdl.Repo.Migrations.AddPropertyInquiries do
  @moduledoc """
  Creates property_inquiries table for homepage listing form submissions.
  """

  use Ecto.Migration

  def up do
    create table(:property_inquiries, primary_key: false) do
      add :id, :uuid, null: false, default: fragment("gen_random_uuid()"), primary_key: true
      add :full_name, :text, null: false
      add :email, :text, null: false
      add :phone, :text, null: false
      add :property_type, :text, null: false
      add :additional_info, :text
      add :email_sent, :boolean, null: false, default: false
      add :email_error, :text

      add :inserted_at, :utc_datetime_usec,
        null: false,
        default: fragment("(now() AT TIME ZONE 'utc')")

      add :updated_at, :utc_datetime_usec,
        null: false,
        default: fragment("(now() AT TIME ZONE 'utc')")
    end
  end

  def down do
    drop table(:property_inquiries)
  end
end
