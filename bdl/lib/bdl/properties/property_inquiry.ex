defmodule Bdl.Properties.PropertyInquiry do
  use Ash.Resource,
    domain: Bdl.Properties,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "property_inquiries"
    repo Bdl.Repo
  end

  attributes do
    uuid_primary_key :id

    attribute :full_name, :string, allow_nil?: false, public?: true
    attribute :email, :string, allow_nil?: false, public?: true
    attribute :phone, :string, allow_nil?: false, public?: true
    attribute :property_type, :string, allow_nil?: false, public?: true
    attribute :additional_info, :string, allow_nil?: true, public?: true

    attribute :email_sent, :boolean, default: false, allow_nil?: false, public?: true
    attribute :email_error, :string, allow_nil?: true, public?: true

    timestamps()
  end

  actions do
    defaults [:read]

    create :submit do
      accept [:full_name, :email, :phone, :property_type, :additional_info]
    end

    update :mark_email_sent do
      accept []
      change set_attribute(:email_sent, true)
      change set_attribute(:email_error, nil)
    end

    update :mark_email_failed do
      accept [:email_error]
      change set_attribute(:email_sent, false)
    end
  end
end
