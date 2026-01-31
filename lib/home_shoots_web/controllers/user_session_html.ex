defmodule HomeShootsWeb.UserSessionHTML do
  use HomeShootsWeb, :html

  embed_templates "user_session_html/*"

  defp local_mail_adapter? do
    Application.get_env(:home_shoots, HomeShoots.Mailer)[:adapter] == Swoosh.Adapters.Local
  end
end
