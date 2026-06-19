defmodule Bdl.PasswordReset do
  @moduledoc """
  ETS-backed store for password reset codes.
  Codes are 6-digit numeric strings, valid for 15 minutes.
  The ETS table is created by the Application and lives for the
  lifetime of the VM — no GenServer/Agent needed.
  """
  require Logger

  @table :password_reset_tokens
  @ttl_seconds 15 * 60

  @doc "Generate and store a reset code for the email. Sends the code via email. Returns the code."
  def create(email) do
    code = :rand.uniform(999_999) |> Integer.to_string() |> String.pad_leading(6, "0")
    expiry = System.system_time(:second) + @ttl_seconds
    :ets.insert(@table, {String.downcase(email), code, expiry})

    email
    |> Bdl.Emails.reset_password(code)
    |> Bdl.Mailer.deliver()
    |> case do
      {:ok, _} -> :ok
      {:error, reason} -> Logger.error("[PasswordReset] email delivery failed: #{inspect(reason)}")
    end

    code
  end

  @doc "Verify the code and delete it. Returns :ok or {:error, :invalid | :expired}."
  def verify(email, code) do
    key = String.downcase(email)

    case :ets.lookup(@table, key) do
      [{^key, ^code, expiry}] ->
        if System.system_time(:second) < expiry do
          :ets.delete(@table, key)
          :ok
        else
          :ets.delete(@table, key)
          {:error, :expired}
        end

      _ ->
        {:error, :invalid}
    end
  end
end
