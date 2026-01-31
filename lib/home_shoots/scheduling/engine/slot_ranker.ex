defmodule HomeShoots.Scheduling.Engine.SlotRanker do
  @moduledoc """
  Ranks available slots using multiple factors to find optimal scheduling.
  Pure functions only - no side effects.

  Ranking factors (weighted):
  1. Travel efficiency - minimize drive time between shoots
  2. Photographer preference - align with preferred start times
  3. Route optimization - favor slots that create efficient routes
  4. Twilight alignment - for twilight shoots, proximity to optimal time
  5. Gap utilization - favor slots that use existing gaps efficiently
  """

  alias HomeShoots.Scheduling.Engine.Types.{TimeSlot, PhotographerSchedule, SchedulingContext}
  alias HomeShoots.Scheduling.Engine.AvailabilityChecker

  # Ranking weights (should sum to 1.0 for normalized scoring)
  @weights %{
    travel_efficiency: 0.35,
    photographer_preference: 0.20,
    route_optimization: 0.25,
    twilight_alignment: 0.10,
    gap_utilization: 0.10
  }

  @doc """
  Ranks slots by computing a composite score based on multiple factors.
  Returns slots sorted by score (highest first).
  """
  @spec rank_slots(
          [TimeSlot.t()],
          PhotographerSchedule.t(),
          SchedulingContext.t(),
          keyword()
        ) :: [TimeSlot.t()]
  def rank_slots(slots, schedule, context, opts \\ []) do
    property_location = Keyword.get(opts, :property_location)
    includes_twilight = Keyword.get(opts, :includes_twilight, false)

    slots
    |> Enum.map(&compute_slot_score(&1, schedule, context, property_location, includes_twilight))
    |> Enum.sort_by(& &1.score, :desc)
  end

  @doc """
  Computes the composite score for a single slot.
  """
  @spec compute_slot_score(
          TimeSlot.t(),
          PhotographerSchedule.t(),
          SchedulingContext.t(),
          map() | nil,
          boolean()
        ) :: TimeSlot.t()
  def compute_slot_score(slot, schedule, context, property_location, includes_twilight) do
    factors = %{
      travel_efficiency: travel_efficiency_score(slot, schedule, context, property_location),
      photographer_preference: preference_score(slot, schedule),
      route_optimization: route_optimization_score(slot, schedule, context, property_location),
      twilight_alignment: twilight_score(slot, context, includes_twilight),
      gap_utilization: gap_utilization_score(slot, schedule)
    }

    # Compute weighted score
    score =
      Enum.reduce(factors, 0.0, fn {factor, value}, acc ->
        weight = Map.get(@weights, factor, 0.0)
        acc + weight * value
      end)

    %{slot | score: score, ranking_factors: factors}
  end

  @doc """
  Calculates travel efficiency score based on travel time to/from adjacent shoots.
  Higher score = less travel time.
  """
  @spec travel_efficiency_score(TimeSlot.t(), PhotographerSchedule.t(), SchedulingContext.t(), map() | nil) :: float()
  def travel_efficiency_score(slot, schedule, context, property_location) do
    if property_location == nil do
      0.5  # Neutral score when no location provided
    else
      {prev_shoot, next_shoot} = AvailabilityChecker.find_adjacent_shoots(slot, schedule.existing_shoots)

      # Get travel times from context
      travel_times = context.travel_times || %{}

      prev_travel = get_travel_time(prev_shoot, property_location, travel_times, schedule.home_location)
      next_travel = get_travel_time(property_location, next_shoot, travel_times, schedule.home_location)

      # Score based on total travel time (lower is better)
      total_travel_minutes = (prev_travel + next_travel) / 60

      cond do
        total_travel_minutes <= 15 -> 1.0
        total_travel_minutes <= 30 -> 0.8
        total_travel_minutes <= 45 -> 0.6
        total_travel_minutes <= 60 -> 0.4
        total_travel_minutes <= 90 -> 0.2
        true -> 0.1
      end
    end
  end

  @doc """
  Calculates preference score based on alignment with photographer's preferred schedule.
  """
  @spec preference_score(TimeSlot.t(), PhotographerSchedule.t()) :: float()
  def preference_score(slot, schedule) do
    preferred_start = time_to_seconds(schedule.preferred_start_time)
    slot_start = time_to_seconds(slot.start_time)

    # Calculate how far from preferred start time
    diff_minutes = abs(slot_start - preferred_start) / 60

    cond do
      diff_minutes <= 30 -> 1.0
      diff_minutes <= 60 -> 0.8
      diff_minutes <= 120 -> 0.6
      diff_minutes <= 180 -> 0.4
      true -> 0.2
    end
  end

  @doc """
  Calculates route optimization score based on geographic clustering.
  """
  @spec route_optimization_score(TimeSlot.t(), PhotographerSchedule.t(), SchedulingContext.t(), map() | nil) :: float()
  def route_optimization_score(slot, schedule, context, property_location) do
    if property_location == nil or Enum.empty?(schedule.existing_shoots) do
      0.5  # Neutral when we can't evaluate route
    else
      {prev_shoot, next_shoot} = AvailabilityChecker.find_adjacent_shoots(slot, schedule.existing_shoots)
      travel_times = context.travel_times || %{}

      # Check if this slot creates a good "chain" in the route
      has_adjacent = prev_shoot != nil or next_shoot != nil

      if has_adjacent do
        # Evaluate if this slot fits well in the existing route
        prev_time = if prev_shoot, do: get_travel_time(prev_shoot, property_location, travel_times, nil), else: 0
        next_time = if next_shoot, do: get_travel_time(property_location, next_shoot, travel_times, nil), else: 0

        # Good routes have short transitions
        avg_transition = (prev_time + next_time) / max(1, (if prev_shoot, do: 1, else: 0) + (if next_shoot, do: 1, else: 0))
        avg_transition_minutes = avg_transition / 60

        cond do
          avg_transition_minutes <= 10 -> 1.0
          avg_transition_minutes <= 20 -> 0.8
          avg_transition_minutes <= 30 -> 0.6
          avg_transition_minutes <= 45 -> 0.4
          true -> 0.2
        end
      else
        0.5  # First shoot of the day - neutral
      end
    end
  end

  @doc """
  Calculates twilight alignment score for shoots requiring twilight.
  """
  @spec twilight_score(TimeSlot.t(), SchedulingContext.t(), boolean()) :: float()
  def twilight_score(_slot, _context, false), do: 0.5  # Neutral if not a twilight shoot

  def twilight_score(slot, context, true) do
    case context.sun_times do
      nil ->
        0.5

      _sun_times ->
        # Check proximity to optimal twilight window
        case slot.twilight_window do
          nil ->
            0.5

          window ->
            optimal_time = time_to_seconds(window.optimal_time)
            slot_end = time_to_seconds(slot.end_time)

            # Ideal: shoot ends right at optimal twilight time
            diff_minutes = abs(slot_end - optimal_time) / 60

            cond do
              diff_minutes <= 15 -> 1.0
              diff_minutes <= 30 -> 0.8
              diff_minutes <= 45 -> 0.5
              diff_minutes <= 60 -> 0.3
              true -> 0.1
            end
        end
    end
  end

  @doc """
  Calculates gap utilization score - favors slots that efficiently use gaps.
  """
  @spec gap_utilization_score(TimeSlot.t(), PhotographerSchedule.t()) :: float()
  def gap_utilization_score(slot, schedule) do
    if Enum.empty?(schedule.existing_shoots) do
      0.5  # First shoot - neutral
    else
      {prev_shoot, next_shoot} = AvailabilityChecker.find_adjacent_shoots(slot, schedule.existing_shoots)

      case {prev_shoot, next_shoot} do
        {nil, nil} ->
          # Isolated slot (shouldn't happen if we have shoots)
          0.5

        {prev, nil} ->
          # Last slot of the day - prefer closer to previous
          gap = AvailabilityChecker.gap_between(prev, slot) || 0
          gap_efficiency_score(gap)

        {nil, next_slot} ->
          # First available slot - prefer closer to next
          gap = AvailabilityChecker.gap_between(slot, next_slot) || 0
          gap_efficiency_score(gap)

        {prev, next_slot} ->
          # Slot fills a gap - highly desirable if it fits well
          prev_gap = AvailabilityChecker.gap_between(prev, slot) || 0
          next_gap = AvailabilityChecker.gap_between(slot, next_slot) || 0
          total_gap = prev_gap + next_gap

          # Favor slots that minimize total gap
          gap_efficiency_score(total_gap)
      end
    end
  end

  # Private helpers

  defp gap_efficiency_score(gap_minutes) do
    cond do
      gap_minutes <= 15 -> 1.0  # Tight fit - very efficient
      gap_minutes <= 30 -> 0.9
      gap_minutes <= 45 -> 0.7
      gap_minutes <= 60 -> 0.5
      gap_minutes <= 90 -> 0.3
      true -> 0.1
    end
  end

  defp get_travel_time(nil, _to, _travel_times, home_location) do
    # No previous shoot - travel from home
    if home_location, do: 15 * 60, else: 0  # Default 15 min from home
  end

  defp get_travel_time(_from, nil, _travel_times, _home_location) do
    0  # No next shoot - no travel penalty
  end

  defp get_travel_time(from, to, travel_times, _home_location) do
    # Try to get cached travel time
    from_loc = get_location(from)
    to_loc = get_location(to)

    key = {from_loc, to_loc}
    Map.get(travel_times, key, 20 * 60)  # Default 20 min if not cached
  end

  defp get_location(%{location: loc}) when is_map(loc), do: loc
  defp get_location(%{lat: _, lng: _} = loc), do: loc
  defp get_location(_), do: nil

  defp time_to_seconds(%Time{} = time) do
    {seconds, _microseconds} = Time.to_seconds_after_midnight(time)
    seconds
  end
end
