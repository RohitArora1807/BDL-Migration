defmodule Bdl.Repo.Migrations.AddStripeFieldsToBuyerApplications do
  use Ecto.Migration

  def up do
    alter table(:buyer_applications) do
      add :stripe_verification_session_id, :text
      add :stripe_verification_status, :text, default: "unverified"
      add :stripe_payment_method_id, :text
      add :card_brand, :text
      add :card_last4, :text
    end
  end

  def down do
    alter table(:buyer_applications) do
      remove :stripe_verification_session_id
      remove :stripe_verification_status
      remove :stripe_payment_method_id
      remove :card_brand
      remove :card_last4
    end
  end
end
