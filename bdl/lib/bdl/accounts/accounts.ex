defmodule Bdl.Accounts do
  use Ash.Domain

  resources do
    resource Bdl.Accounts.User
    resource Bdl.Accounts.Token
    resource Bdl.Accounts.BuyerProfile
    resource Bdl.Accounts.SellerProfile
    resource Bdl.Accounts.BuyerApplication
    resource Bdl.Accounts.BuyerDocument
  end

  # authenticate/2 and register/1 are gone — replaced by Ash actions:
  #   register  → Ash.Changeset.for_create(User, :register_with_password, attrs) |> Ash.create()
  #   sign in   → Ash.Query.for_read(User, :sign_in_with_password, attrs) |> Ash.read_one()
  # Both are called directly from LiveView; no manual Pbkdf2 calls needed.

  def get_by_id(id), do: Ash.get(Bdl.Accounts.User, id)
end
