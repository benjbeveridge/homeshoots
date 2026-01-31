defmodule HomeShoots.Adapters.MapsMock do
  @moduledoc """
  Mock implementation of MapsAdapter for testing.

  Returns configurable or default travel times.
  In tests, use Mox to define expectations instead.
  """

  @behaviour HomeShoots.Adapters.MapsAdapter

  # Default travel time: 20 minutes, 10 miles
  @default_duration_seconds 20 * 60
  @default_distance_meters 16_093  # ~10 miles

  @impl true
  def get_travel_time(_origin, _destination, opts \\ []) do
    duration = Keyword.get(opts, :mock_duration_seconds, @default_duration_seconds)
    distance = Keyword.get(opts, :mock_distance_meters, @default_distance_meters)

    {:ok,
     %{
       duration_seconds: duration,
       distance_meters: distance,
       duration_in_traffic_seconds: round(duration * 1.1)
     }}
  end

  @impl true
  def get_distance_matrix(origins, destinations, opts \\ []) do
    duration = Keyword.get(opts, :mock_duration_seconds, @default_duration_seconds)
    distance = Keyword.get(opts, :mock_distance_meters, @default_distance_meters)

    travel_result = %{
      duration_seconds: duration,
      distance_meters: distance,
      duration_in_traffic_seconds: round(duration * 1.1)
    }

    # Build a matrix where every cell has the same mock result
    rows =
      Enum.map(origins, fn _origin ->
        Enum.map(destinations, fn _dest -> travel_result end)
      end)

    {:ok,
     %{
       origins: origins,
       destinations: destinations,
       rows: rows
     }}
  end

  @impl true
  def geocode(address, _opts \\ []) do
    # Return mock coordinates based on address hash for consistency
    hash = :erlang.phash2(address)
    lat = 40.0 + rem(hash, 1000) / 10000
    lng = -111.0 - rem(hash, 500) / 10000

    {:ok,
     %{
       lat: lat,
       lng: lng,
       formatted_address: address
     }}
  end
end
