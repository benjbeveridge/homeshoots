defmodule HomeShoots.Booking.SlotFinder do
  @moduledoc """
  Finds available booking slots by coordinating between the database,
  external adapters, and the scheduling engine.

  This module bridges the pure scheduling engine with the application's
  data layer and external services.
  """

  alias HomeShoots.Repo
  alias HomeShoots.Scheduling
  alias HomeShoots.Scheduling.{Shoot, PhotographerTerritory}
  alias HomeShoots.Accounts.Photographer

  alias HomeShoots.Scheduling.Engine.Scheduler
  alias HomeShoots.Scheduling.Engine.Types.{
    SlotRequest,
    PhotographerSchedule,
    SchedulingContext,
    SlotResult
  }

  alias HomeShoots.Adapters.{CalendarAdapter, MapsAdapter, SunAdapter}

  import Ecto.Query

  @doc """
  Finds available slots for a booking request.

  ## Parameters
    - `params` - Map with:
      - `:date` - The date to find slots for (required)
      - `:territory_id` - Territory ID (required)
      - `:duration_minutes` - Total shoot duration (required)
      - `:property_address` - Property address string (optional)
      - `:property_location` - %{lat, lng} coordinates (optional)
      - `:booking_mode` - :specific_time, :time_of_day, :anytime, :anytime_after_date
      - `:time_preference` - :morning, :afternoon, :evening (for time_of_day mode)
      - `:photographer_id` - Specific photographer ID (optional)
      - `:includes_twilight` - Whether shoot includes twilight (optional)

  ## Returns
    - `{:ok, SlotResult.t()}` with ranked available slots
    - `{:error, reason}` if slots cannot be found
  """
  @spec find_slots(map()) :: {:ok, SlotResult.t()} | {:error, term()}
  def find_slots(params) do
    with {:ok, territory} <- get_territory(params.territory_id),
         {:ok, photographers} <- get_photographers_for_territory(territory.id, params),
         {:ok, schedules} <- build_photographer_schedules(photographers, params.date, params),
         {:ok, context} <- build_scheduling_context(schedules, territory, params) do
      request = build_slot_request(params)
      Scheduler.find_slots(request, context)
    end
  end

  @doc """
  Finds slots for multiple dates (useful for date picker).
  Returns a map of date => slot count.
  """
  @spec find_availability_summary(map(), [Date.t()]) :: {:ok, %{Date.t() => integer()}} | {:error, term()}
  def find_availability_summary(params, dates) do
    results =
      dates
      |> Task.async_stream(fn date ->
        case find_slots(Map.put(params, :date, date)) do
          {:ok, result} -> {date, length(result.slots)}
          {:error, _} -> {date, 0}
        end
      end, max_concurrency: 4, timeout: 10_000)
      |> Enum.map(fn {:ok, result} -> result end)
      |> Enum.into(%{})

    {:ok, results}
  end

  @doc """
  Validates that a specific slot is still available for booking.
  """
  @spec validate_slot_available(map()) :: :ok | {:error, term()}
  def validate_slot_available(params) do
    with {:ok, result} <- find_slots(params) do
      slot_matches? = Enum.any?(result.slots, fn slot ->
        slot.photographer_id == params.photographer_id and
          slot.start_time == params.start_time and
          slot.date == params.date
      end)

      if slot_matches? do
        :ok
      else
        {:error, :slot_no_longer_available}
      end
    end
  end

  # Private functions

  defp get_territory(territory_id) do
    case Scheduling.get_territory_by_id(territory_id) do
      nil -> {:error, :territory_not_found}
      territory -> {:ok, territory}
    end
  end

  defp get_photographers_for_territory(territory_id, params) do
    query =
      from p in Photographer,
        join: pt in PhotographerTerritory,
        on: pt.photographer_id == p.id,
        where: pt.territory_id == ^territory_id,
        where: p.active == true,
        preload: [:user]

    # Filter to specific photographer if requested
    query =
      if params[:photographer_id] do
        where(query, [p], p.id == ^params.photographer_id)
      else
        query
      end

    photographers = Repo.all(query)

    if Enum.empty?(photographers) do
      {:error, :no_photographers_available}
    else
      {:ok, photographers}
    end
  end

  defp build_photographer_schedules(photographers, date, params) do
    schedules =
      Enum.map(photographers, fn photographer ->
        build_single_schedule(photographer, date, params)
      end)

    {:ok, schedules}
  end

  defp build_single_schedule(photographer, date, _params) do
    # Get existing shoots for the day
    existing_shoots = get_existing_shoots(photographer.id, date)

    # Get calendar blocks from external calendar
    calendar_blocks = get_calendar_blocks(photographer, date)

    # Parse business hours from photographer settings
    {day_start, day_end} = parse_business_hours(photographer.business_hours, date)

    %PhotographerSchedule{
      photographer_id: photographer.id,
      date: date,
      business_hours: {day_start, day_end},
      existing_shoots: existing_shoots,
      calendar_blocks: calendar_blocks,
      home_location: nil,  # Could be loaded from photographer profile
      max_shoots: photographer.max_daily_shoots || 8,
      preferred_start_time: photographer.preferred_start_time || ~T[09:00:00]
    }
  end

  defp get_existing_shoots(photographer_id, date) do
    Shoot
    |> where([s], s.photographer_id == ^photographer_id)
    |> where([s], s.scheduled_date == ^date)
    |> where([s], s.status not in ["cancelled", "rescheduled"])
    |> select([s], %{
      id: s.id,
      start_time: s.scheduled_time,
      duration_minutes: s.duration_minutes,
      location: %{lat: s.latitude, lng: s.longitude}
    })
    |> Repo.all()
  end

  defp get_calendar_blocks(photographer, date) do
    if photographer.google_calendar_id do
      date_range = {date, date}

      case CalendarAdapter.get_busy_periods(photographer.google_calendar_id, date_range) do
        {:ok, busy_periods} ->
          Enum.map(busy_periods, fn period ->
            %{
              start_time: DateTime.to_time(period.start_time),
              end_time: DateTime.to_time(period.end_time)
            }
          end)

        {:error, _} ->
          []
      end
    else
      []
    end
  end

  defp parse_business_hours(nil, _date), do: {~T[09:00:00], ~T[17:00:00]}
  defp parse_business_hours(hours, date) when is_map(hours) do
    day_of_week = Date.day_of_week(date)
    day_name = day_name(day_of_week)

    case Map.get(hours, day_name) do
      nil ->
        {~T[09:00:00], ~T[17:00:00]}

      %{"start" => start_str, "end" => end_str} ->
        {parse_time(start_str), parse_time(end_str)}

      %{start: start_time, end: end_time} ->
        {start_time, end_time}

      _ ->
        {~T[09:00:00], ~T[17:00:00]}
    end
  end

  defp day_name(1), do: "monday"
  defp day_name(2), do: "tuesday"
  defp day_name(3), do: "wednesday"
  defp day_name(4), do: "thursday"
  defp day_name(5), do: "friday"
  defp day_name(6), do: "saturday"
  defp day_name(7), do: "sunday"

  defp parse_time(time_str) when is_binary(time_str) do
    case Time.from_iso8601(time_str) do
      {:ok, time} -> time
      _ -> ~T[09:00:00]
    end
  end
  defp parse_time(%Time{} = time), do: time
  defp parse_time(_), do: ~T[09:00:00]

  defp build_scheduling_context(schedules, territory, params) do
    # Get sun times if twilight is requested
    sun_times =
      if params[:includes_twilight] do
        location = %{
          lat: Decimal.to_float(territory.center_lat),
          lng: Decimal.to_float(territory.center_lng)
        }

        case SunAdapter.get_sun_times(params.date, location) do
          {:ok, times} -> times
          _ -> nil
        end
      else
        nil
      end

    # Get travel times if property location is provided
    travel_times =
      if params[:property_location] do
        fetch_travel_times(schedules, params.property_location)
      else
        %{}
      end

    {:ok, %SchedulingContext{
      photographers: schedules,
      territory: %{
        id: territory.id,
        name: territory.name,
        center_lat: territory.center_lat,
        center_lng: territory.center_lng
      },
      travel_times: travel_times,
      sun_times: sun_times,
      current_time: DateTime.utc_now()
    }}
  end

  defp fetch_travel_times(schedules, property_location) do
    # Collect all unique locations from existing shoots
    shoot_locations =
      schedules
      |> Enum.flat_map(& &1.existing_shoots)
      |> Enum.map(& &1.location)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    if Enum.empty?(shoot_locations) do
      %{}
    else
      # Fetch travel times from property to/from each shoot location
      case MapsAdapter.get_distance_matrix([property_location], shoot_locations) do
        {:ok, matrix} ->
          build_travel_time_map(property_location, shoot_locations, matrix)

        _ ->
          %{}
      end
    end
  end

  defp build_travel_time_map(property, destinations, matrix) do
    # Build a map of {from, to} => duration_seconds
    [row] = matrix.rows

    destinations
    |> Enum.zip(row)
    |> Enum.reduce(%{}, fn {dest, result}, acc ->
      acc
      |> Map.put({property, dest}, result.duration_seconds)
      |> Map.put({dest, property}, result.duration_seconds)
    end)
  end

  defp build_slot_request(params) do
    %SlotRequest{
      date: params.date,
      territory_id: params.territory_id,
      duration_minutes: params.duration_minutes,
      property_location: params[:property_location],
      booking_mode: params[:booking_mode] || :specific_time,
      time_preference: params[:time_preference],
      photographer_id: params[:photographer_id],
      includes_twilight: params[:includes_twilight] || false
    }
  end
end
