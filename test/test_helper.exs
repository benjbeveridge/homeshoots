ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(HomeShoots.Repo, :manual)

# Set up Mox for adapter testing
Mox.defmock(HomeShoots.Adapters.CalendarMox, for: HomeShoots.Adapters.CalendarAdapter)
Mox.defmock(HomeShoots.Adapters.MapsMox, for: HomeShoots.Adapters.MapsAdapter)
Mox.defmock(HomeShoots.Adapters.SunMox, for: HomeShoots.Adapters.SunAdapter)
