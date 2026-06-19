defmodule Bdl.RateLimiter do
  @moduledoc """
  Hammer-backed rate limiting for auth endpoints.

  Limits are per IP address (or socket ID as fallback).
  All windows use ETS storage — no Redis required.
  """

  # 10 login attempts per IP per 15 minutes
  @login_limit 10
  @login_window_ms :timer.minutes(15)

  # 5 register attempts per IP per hour
  @register_limit 5
  @register_window_ms :timer.hours(1)

  # 3 password reset requests per email per hour
  @reset_limit 3
  @reset_window_ms :timer.hours(1)

  @spec check_login(String.t()) :: :ok | {:error, :rate_limited, non_neg_integer()}
  def check_login(ip) do
    check("login:#{ip}", @login_window_ms, @login_limit)
  end

  @spec check_register(String.t()) :: :ok | {:error, :rate_limited, non_neg_integer()}
  def check_register(ip) do
    check("register:#{ip}", @register_window_ms, @register_limit)
  end

  @spec check_password_reset(String.t()) :: :ok | {:error, :rate_limited, non_neg_integer()}
  def check_password_reset(email) do
    check("reset:#{email}", @reset_window_ms, @reset_limit)
  end

  defp check(key, window_ms, limit) do
    case Hammer.check_rate(key, window_ms, limit) do
      {:allow, _count} -> :ok
      {:deny, _limit} -> {:error, :rate_limited, retry_after_seconds(window_ms)}
    end
  end

  defp retry_after_seconds(window_ms), do: div(window_ms, 1_000)
end
