defmodule HomeShoots.Adapters.SunAdapter do
  @moduledoc """
  Behaviour for sun position/timing integrations.

  Provides a contract for:
  - Getting sunrise/sunset times for a location and date
  - Calculating twilight periods (golden hour, blue hour)
  - Determining if a time is suitable for twilight photography
  """

  @type sun_times :: %{
          sunrise: Time.t(),
          sunset: Time.t(),
          solar_noon: Time.t(),
          day_length_seconds: integer(),
          civil_twilight_begin: Time.t(),
          civil_twilight_end: Time.t(),
          golden_hour_morning_end: Time.t(),
          golden_hour_evening_start: Time.t()
        }

  @type location :: %{lat: float(), lng: float()}

  @doc """
  Gets sun times for a specific date and location.
  Returns sunrise, sunset, and twilight times.
  """
  @callback get_sun_times(
              date :: Date.t(),
              location :: location(),
              opts :: keyword()
            ) :: {:ok, sun_times()} | {:error, term()}

  @doc """
  Calculates the optimal twilight photography window for a date/location.
  Returns the recommended start time for twilight shoots.
  """
  @callback get_twilight_window(
              date :: Date.t(),
              location :: location(),
              opts :: keyword()
            ) ::
              {:ok, %{start_time: Time.t(), end_time: Time.t(), optimal_time: Time.t()}}
              | {:error, term()}

  @doc """
  Returns the configured adapter module.
  """
  def adapter do
    Application.get_env(:home_shoots, :sun_adapter, HomeShoots.Adapters.SunMock)
  end

  # Delegate functions to configured adapter
  def get_sun_times(date, location, opts \\ []) do
    adapter().get_sun_times(date, location, opts)
  end

  def get_twilight_window(date, location, opts \\ []) do
    adapter().get_twilight_window(date, location, opts)
  end
end
