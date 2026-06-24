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

  def property_inquiry(inquiry) do
    {_name, to_email} = from()

    new()
    |> to(to_email)
    |> from(from())
    |> reply_to(inquiry.email)
    |> subject("New Property Listing Inquiry — #{inquiry.full_name}")
    |> text_body("""
    New listing inquiry submitted via BidLightning.

    ────────────────────────────────
    Name:           #{inquiry.full_name}
    Email:          #{inquiry.email}
    Phone:          #{inquiry.phone}
    Property Type:  #{inquiry.property_type}
    ────────────────────────────────

    #{if inquiry.additional_info && inquiry.additional_info != "", do: "Notes:\n#{inquiry.additional_info}\n\n", else: ""}
    Submitted: #{DateTime.utc_now() |> Calendar.strftime("%B %d, %Y at %H:%M UTC")}

    Reply directly to this email to contact the seller.

    — BidLightning
    """)
  end
end
