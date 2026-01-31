defmodule HomeShoots.Adapters.MapsAdapter do
  @moduledoc """
  Behaviour for maps/routing integrations (Google Maps, etc).

  Provides a contract for:
  - Calculating travel time between locations
  - Getting distance between locations
  - Batch travel time calculations for route optimization
  """

  @type location :: %{lat: float(), lng: float()} | String.t()

  @type travel_result :: %{
          duration_seconds: integer(),
          distance_meters: integer(),
          duration_in_traffic_seconds: integer() | nil
        }

  @type matrix_result :: %{
          origins: [location()],
          destinations: [location()],
          rows: [[travel_result()]]
        }

  @doc """
  Calculates travel time and distance between two locations.
  """
  @callback get_travel_time(
              origin :: location(),
              destination :: location(),
              opts :: keyword()
            ) :: {:ok, travel_result()} | {:error, term()}

  @doc """
  Calculates travel times for a matrix of origins and destinations.
  Useful for optimizing routes with multiple stops.
  """
  @callback get_distance_matrix(
              origins :: [location()],
              destinations :: [location()],
              opts :: keyword()
            ) :: {:ok, matrix_result()} | {:error, term()}

  @doc """
  Geocodes an address string to lat/lng coordinates.
  """
  @callback geocode(
              address :: String.t(),
              opts :: keyword()
            ) :: {:ok, %{lat: float(), lng: float(), formatted_address: String.t()}} | {:error, term()}

  @doc """
  Returns the configured adapter module.
  """
  def adapter do
    Application.get_env(:home_shoots, :maps_adapter, HomeShoots.Adapters.MapsMock)
  end

  # Delegate functions to configured adapter
  def get_travel_time(origin, destination, opts \\ []) do
    adapter().get_travel_time(origin, destination, opts)
  end

  def get_distance_matrix(origins, destinations, opts \\ []) do
    adapter().get_distance_matrix(origins, destinations, opts)
  end

  def geocode(address, opts \\ []) do
    adapter().geocode(address, opts)
  end
end
