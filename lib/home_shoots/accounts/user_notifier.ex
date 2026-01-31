defmodule HomeShoots.Accounts.UserNotifier do
  import Swoosh.Email

  alias HomeShoots.Mailer
  alias HomeShoots.Accounts.User

  # Delivers the email using the application mailer.
  defp deliver(recipient, subject, body) do
    email =
      new()
      |> to(recipient)
      |> from({"HomeShoots", "contact@example.com"})
      |> subject(subject)
      |> text_body(body)

    with {:ok, _metadata} <- Mailer.deliver(email) do
      {:ok, email}
    end
  end

  @doc """
  Deliver instructions to update a user email.
  """
  def deliver_update_email_instructions(user, url) do
    deliver(user.email, "Update email instructions", """

    ==============================

    Hi #{user.email},

    You can change your email by visiting the URL below:

    #{url}

    If you didn't request this change, please ignore this.

    ==============================
    """)
  end

  @doc """
  Deliver instructions to log in with a magic link.
  """
  def deliver_login_instructions(user, url) do
    case user do
      %User{confirmed_at: nil} -> deliver_confirmation_instructions(user, url)
      _ -> deliver_magic_link_instructions(user, url)
    end
  end

  defp deliver_magic_link_instructions(user, url) do
    deliver(user.email, "Log in instructions", """

    ==============================

    Hi #{user.email},

    You can log into your account by visiting the URL below:

    #{url}

    If you didn't request this email, please ignore this.

    ==============================
    """)
  end

  defp deliver_confirmation_instructions(user, url) do
    deliver(user.email, "Confirmation instructions", """

    ==============================

    Hi #{user.email},

    You can confirm your account by visiting the URL below:

    #{url}

    If you didn't create an account with us, please ignore this.

    ==============================
    """)
  end

  @doc """
  Deliver invitation email to a new photographer.
  """
  def deliver_photographer_invitation(user, url) do
    name = if user.first_name, do: user.first_name, else: user.email

    deliver(user.email, "You're invited to join HomeShoots as a Photographer", """

    ==============================

    Hi #{name},

    You've been invited to join HomeShoots as a photographer!

    Click the link below to set up your account and get started:

    #{url}

    Once you log in, you'll be able to:
    - View your assigned shoots
    - Manage your schedule
    - Track your earnings

    This link will expire in 7 days. If you have any questions,
    please contact our team.

    Welcome to the HomeShoots team!

    ==============================
    """)
  end
end
