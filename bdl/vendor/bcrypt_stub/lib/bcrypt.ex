defmodule Bcrypt do
  @moduledoc false
  # Stub module — bcrypt_elixir cannot compile on this platform (no C build tools).
  # This stub satisfies ash_authentication's compile-time dependency. At runtime,
  # these functions are never called because we use Pbkdf2HashProvider instead.

  def hash_pwd_salt(_password, _opts \\ []) do
    raise "Bcrypt is not supported on this platform. Configure Pbkdf2HashProvider instead."
  end

  def verify_pass(_password, _hash), do: false
  def no_user_verify(_opts \\ []), do: false

  def check_pass(_user, _password, _opts \\ []) do
    {:error, "not configured"}
  end
end

defmodule BcryptElixir do
  @moduledoc false
  defdelegate hash_pwd_salt(password), to: Bcrypt
  defdelegate verify_pass(password, hash), to: Bcrypt
  defdelegate no_user_verify(), to: Bcrypt
end
