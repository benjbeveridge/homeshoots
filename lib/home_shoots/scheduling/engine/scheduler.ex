defmodule HomeShoots.Scheduling.Engine.Scheduler do
  @moduledoc """
  Main entry point for the scheduling engine.
  Orchestrates slot generation, availability checking, and ranking.

  This module provides pure functions that take all required data as input
  and return scheduling results without side effects. External data (calendar
  events, travel times, sun times) must be fetched by the caller and passed in.

  ## Usage

      # Build the request
      request = %SlotRequest{
        date: ~D[2024-03-15],
        territory_id: "salt-lake-city",
        duration_minutes: 60,
        property_location: %{lat: 40.7608, lng: -111.8910},
        booking_mode: :time_of_day,
        time_preference: :morning
      }

      # Build context with external data
      context = %SchedulingContext{
        photographers: [schedule1, schedule2],
        territory: territory,
        travel_times: travel_time_cache,
        sun_times: sun_times
      }

      # Find available slots
      {:ok, result} = Scheduler.find_slots(request, context)

  """

  alias HomeShoots.Scheduling.Engine.{
    SlotGenerator,
    AvailabilityChecker,
    SlotRanker
  }

  alias HomeShoots.Scheduling.Engine.Types.{
    SlotRequest,
    TimeSlot,
    PhotographerSchedule,
    SchedulingContext,
    SlotResult
  }

  @doc """
  Finds available slots for a booking request.
  Returns ranked slots across all available photographers.
  """
  @spec find_slots(SlotRequest.t(), SchedulingContext.t()) ::
          {:ok, SlotResult.t()} | {:error, term()}
  def find_slots(%SlotRequest{} = request, %SchedulingContext{} = context) do
    with :ok <- validate_request(request, context) do
      photographer_slots =
        context.photographers
        |> Enum.filter(&photographer_covers_territory?(&1, request, context))
        |> Enum.map(&find_photographer_slots(&1, request, context))
        |> Enum.reject(&Enum.empty?/1)
        |> Enum.into(%{}, fn slots ->
          photographer_id = hd(slots).photographer_id
          {photographer_id, slots}
        end)

      # Flatten and sort all slots
      all_slots =
        photographer_slots
        |> Map.values()
        |> List.flatten()
        |> Enum.sort_by(& &1.score, :desc)

      best_slot = List.first(all_slots)

      {:ok,
       %SlotResult{
         slots: all_slots,
         photographer_slots: photographer_slots,
         best_slot: best_slot,
         request: request,
         context: context
       }}
    end
  end

  @doc """
  Finds available slots for a specific photographer.
  """
  @spec find_photographer_slots(PhotographerSchedule.t(), SlotRequest.t(), SchedulingContext.t()) ::
          [TimeSlot.t()]
  def find_photographer_slots(%PhotographerSchedule{} = schedule, %SlotRequest{} = request, %SchedulingContext{} = context) do
    # Generate potential slots
    slots =
      if request.includes_twilight and context.sun_times do
        # For twilight shoots, generate special twilight slots
        twilight_window = get_twilight_window(context)
        SlotGenerator.generate_twilight_slots(
          request.date,
          twilight_window,
          request.duration_minutes,
          schedule.photographer_id
        )
      else
        SlotGenerator.generate_slots(schedule, request)
      end

    # Filter to available slots
    available_slots = AvailabilityChecker.filter_available(slots, schedule)

    # Rank the slots
    SlotRanker.rank_slots(
      available_slots,
      schedule,
      context,
      property_location: request.property_location,
      includes_twilight: request.includes_twilight
    )
  end

  @doc """
  Validates a slot can be booked (final check before booking).
  """
  @spec validate_slot(TimeSlot.t(), PhotographerSchedule.t()) :: :ok | {:error, term()}
  def validate_slot(%TimeSlot{} = slot, %PhotographerSchedule{} = schedule) do
    cond do
      not AvailabilityChecker.slot_available?(slot, schedule) ->
        {:error, :slot_no_longer_available}

      length(schedule.existing_shoots) >= schedule.max_shoots ->
        {:error, :max_shoots_reached}

      true ->
        :ok
    end
  end

  @doc """
  Computes travel time impact for a slot.
  Returns estimated additional travel time in minutes.
  """
  @spec compute_travel_impact(TimeSlot.t(), PhotographerSchedule.t(), SchedulingContext.t(), map()) ::
          %{total_minutes: integer(), from_previous: integer(), to_next: integer()}
  def compute_travel_impact(slot, schedule, context, property_location) do
    {prev_shoot, next_shoot} = AvailabilityChecker.find_adjacent_shoots(slot, schedule.existing_shoots)
    travel_times = context.travel_times || %{}

    from_previous =
      case prev_shoot do
        nil -> 0
        shoot -> get_travel_minutes(shoot, property_location, travel_times)
      end

    to_next =
      case next_shoot do
        nil -> 0
        shoot -> get_travel_minutes(property_location, shoot, travel_times)
      end

    %{
      total_minutes: from_previous + to_next,
      from_previous: from_previous,
      to_next: to_next
    }
  end

  @doc """
  Groups slots by time period for UI display.
  """
  @spec group_slots_by_period([TimeSlot.t()]) :: %{atom() => [TimeSlot.t()]}
  def group_slots_by_period(slots) do
    Enum.group_by(slots, fn slot ->
      hour = slot.start_time.hour

      cond do
        hour < 12 -> :morning
        hour < 17 -> :afternoon
        true -> :evening
      end
    end)
  end

  @doc """
  Returns the best slot for each time period.
  Useful for showing "best morning slot", "best afternoon slot", etc.
  """
  @spec best_slots_by_period([TimeSlot.t()]) :: %{atom() => TimeSlot.t()}
  def best_slots_by_period(slots) do
    slots
    |> group_slots_by_period()
    |> Enum.map(fn {period, period_slots} ->
      best = Enum.max_by(period_slots, & &1.score, fn -> nil end)
      {period, best}
    end)
    |> Enum.reject(fn {_, slot} -> is_nil(slot) end)
    |> Enum.into(%{})
  end

  # Private functions

  defp validate_request(%SlotRequest{} = request, %SchedulingContext{} = context) do
    cond do
      Enum.empty?(context.photographers) ->
        {:error, :no_photographers_available}

      request.duration_minutes <= 0 ->
        {:error, :invalid_duration}

      is_nil(request.territory_id) ->
        {:error, :territory_required}

      true ->
        :ok
    end
  end

  defp photographer_covers_territory?(%PhotographerSchedule{} = schedule, %SlotRequest{} = request, %SchedulingContext{} = _context) do
    # If photographer_id is specified in request, only include that photographer
    if request.photographer_id do
      schedule.photographer_id == request.photographer_id
    else
      # In a real implementation, check if photographer serves the territory
      # For now, assume all photographers in context are valid for the territory
      true
    end
  end

  defp get_twilight_window(%SchedulingContext{sun_times: nil}) do
    # Default twilight window if sun times not available
    %{
      start_time: ~T[17:00:00],
      end_time: ~T[20:00:00],
      optimal_time: ~T[18:30:00]
    }
  end

  defp get_twilight_window(%SchedulingContext{sun_times: sun_times}) do
    # Extract twilight window from sun times
    %{
      start_time: sun_times[:golden_hour_evening_start] || ~T[17:00:00],
      end_time: sun_times[:civil_twilight_end] || ~T[20:00:00],
      optimal_time: sun_times[:sunset] || ~T[18:30:00]
    }
  end

  defp get_travel_minutes(from, to, travel_times) do
    # Try to find cached travel time
    from_loc = get_location(from)
    to_loc = get_location(to)

    if from_loc && to_loc do
      case Map.get(travel_times, {from_loc, to_loc}) do
        nil -> 20  # Default 20 minutes
        seconds -> div(seconds, 60)
      end
    else
      20  # Default
    end
  end

  defp get_location(%{location: %{lat: _, lng: _} = loc}), do: loc
  defp get_location(%{lat: _, lng: _} = loc), do: loc
  defp get_location(_), do: nil
end
