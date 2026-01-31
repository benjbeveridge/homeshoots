defmodule HomeShoots.Adapters.SunMock do
  @moduledoc """
  Mock implementation of SunAdapter for testing.

  Returns reasonable default sun times for Salt Lake City area.
  Times vary slightly based on date to simulate seasonal changes.
  In tests, use Mox to define expectations instead.
  """

  @behaviour HomeShoots.Adapters.SunAdapter

  @impl true
  def get_sun_times(date, _location, opts \\ []) do
    # Calculate approximate times based on day of year
    day_of_year = Date.day_of_year(date)

    # Summer has later sunsets, winter has earlier
    # Peak daylight around day 172 (June 21)
    offset_minutes = round(120 * :math.sin((day_of_year - 80) * :math.pi() / 182.5))

    base_sunrise = ~T[06:30:00]
    base_sunset = ~T[18:30:00]

    sunrise = shift_time(base_sunrise, -offset_minutes)
    sunset = shift_time(base_sunset, offset_minutes)

    sun_times =
      Keyword.get(opts, :mock_sun_times, %{
        sunrise: sunrise,
        sunset: sunset,
        solar_noon: ~T[12:30:00],
        day_length_seconds: Time.diff(sunset, sunrise),
        civil_twilight_begin: shift_time(sunrise, -30),
        civil_twilight_end: shift_time(sunset, 30),
        golden_hour_morning_end: shift_time(sunrise, 60),
        golden_hour_evening_start: shift_time(sunset, -60)
      })

    {:ok, sun_times}
  end

  @impl true
  def get_twilight_window(date, location, opts \\ []) do
    {:ok, sun_times} = get_sun_times(date, location, opts)

    # Twilight window starts ~45 minutes before sunset
    # and ends ~30 minutes after sunset
    start_time = shift_time(sun_times.sunset, -45)
    end_time = shift_time(sun_times.sunset, 30)

    # Optimal time is about 15 minutes before sunset
    optimal_time = shift_time(sun_times.sunset, -15)

    {:ok,
     %{
       start_time: start_time,
       end_time: end_time,
       optimal_time: optimal_time
     }}
  end

  defp shift_time(time, minutes) do
    {seconds, _microseconds} = Time.to_seconds_after_midnight(time)
    total_seconds = seconds + minutes * 60

    # Clamp to valid range
    total_seconds =
      total_seconds
      |> max(0)
      |> min(86_399)

    Time.from_seconds_after_midnight(total_seconds)
  end
end
