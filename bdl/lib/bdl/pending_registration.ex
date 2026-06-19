defmodule Bdl.PendingRegistration do
  @moduledoc """
  ETS-backed store for pending email verifications during registration.
  Registration params are held for 15 minutes. The account is only
  created in the DB once the user proves ownership of the email address.
  """

  @table :pending_registrations
  @ttl_seconds 15 * 60

  @doc "Store registration params and return a 6-digit verification code."
  def store(email, params) do
    code = :rand.uniform(999_999) |> Integer.to_string() |> String.pad_leading(6, "0")
    expiry = System.system_time(:second) + @ttl_seconds
    :ets.insert(@table, {String.downcase(email), code, params, expiry})
    code
  end

  @doc "Verify the code. On success, deletes the entry and returns {:ok, params}."
  def verify(email, code) do
    key = String.downcase(email)

    case :ets.lookup(@table, key) do
      [{^key, ^code, params, expiry}] ->
        if System.system_time(:second) < expiry do
          :ets.delete(@table, key)
          {:ok, params}
        else
          :ets.delete(@table, key)
          {:error, :expired}
        end

      _ ->
        {:error, :invalid}
    end
  end
end
