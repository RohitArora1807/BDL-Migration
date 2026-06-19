defmodule Bdl.Accounts.BuyerDocument do
  use Ash.Resource,
    domain: Bdl.Accounts,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "buyer_documents"
    repo Bdl.Repo

    references do
      reference :buyer_application, on_delete: :delete
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :document_type, :string, allow_nil?: false, public?: true
    attribute :file_name, :string, allow_nil?: false, public?: true
    attribute :file_path, :string, allow_nil?: false, public?: true

    timestamps()
  end

  relationships do
    belongs_to :buyer_application, Bdl.Accounts.BuyerApplication,
      allow_nil?: false,
      public?: true,
      attribute_type: :uuid
  end

  actions do
    defaults [:read, :destroy]

    create :upload do
      accept [:document_type, :file_name, :file_path, :buyer_application_id]
    end

    read :for_application do
      argument :buyer_application_id, :uuid, allow_nil?: false
      filter expr(buyer_application_id == ^arg(:buyer_application_id))
    end
  end
end
