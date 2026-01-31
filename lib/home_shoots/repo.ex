defmodule HomeShoots.Repo do
  use Ecto.Repo,
    otp_app: :home_shoots,
    adapter: Ecto.Adapters.Postgres
end
