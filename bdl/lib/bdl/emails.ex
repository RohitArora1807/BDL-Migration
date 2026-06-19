defmodule Bdl.Emails do
  import Swoosh.Email

  defp from do
    cfg = Application.get_env(:bdl, :mailer_from, [])
    {cfg[:name] || "BidLightning", cfg[:email] || "noreply@example.com"}
  end

  def verify_registration(to_email, code) do
    new()
    |> to(to_email)
    |> from(from())
    |> subject("Verify your BidLightning account")
    |> text_body("""
    Hi,

    Thanks for signing up! Your email verification code is:

        #{code}

    This code expires in 15 minutes. If you did not create an account,
    you can safely ignore this email.

    — The BidLightning Team
    """)
  end

  def reset_password(to_email, code) do
    new()
    |> to(to_email)
    |> from(from())
    |> subject("Your BidLightning password reset code")
    |> text_body("""
    Hi,

    Your password reset code is:

        #{code}

    This code expires in 15 minutes. If you did not request a password
    reset you can safely ignore this email.

    — The BidLightning Team
    """)
  end
end
