defmodule Bdl.Accounts.Pbkdf2HashProvider do
  @moduledoc false
  @behaviour AshAuthentication.HashProvider

  @impl AshAuthentication.HashProvider
  def hash(password) do
    {:ok, Pbkdf2.hash_pwd_salt(password)}
  end

  @impl AshAuthentication.HashProvider
  def valid?(password, hash) when is_binary(hash) do
    Pbkdf2.verify_pass(password, hash)
  end

  def valid?(_, _), do: false

  @impl AshAuthentication.HashProvider
  def simulate do
    Pbkdf2.no_user_verify()
    :ok
  end
end
