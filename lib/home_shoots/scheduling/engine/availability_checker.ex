defmodule HomeShoots.Scheduling.Engine.AvailabilityChecker do
  @moduledoc """
  Checks slot availability against existing schedule constraints.
  Pure functions only - no side effects.
  """

  alias HomeShoots.Scheduling.Engine.Types.{TimeSlot, PhotographerSchedule}

  # Buffer time before/after shoots for travel and setup
  @buffer_minutes 15

  @doc """
  Filters slots to only those that are available (don't conflict with existing bookings).
  """
  @spec filter_available(
          [TimeSlot.t()],
          PhotographerSchedule.t(),
          keyword()
        ) :: [TimeSlot.t()]
  def filter_available(slots, %PhotographerSchedule{} = schedule, opts \\ []) do
    buffer = Keyword.get(opts, :buffer_minutes, @buffer_minutes)

    slots
    |> Enum.filter(&slot_available?(&1, schedule, buffer))
    |> enforce_max_shoots(schedule)
  end

  @doc """
  Checks if a single slot is available given the schedule constraints.
  """
  @spec slot_available?(TimeSlot.t(), PhotographerSchedule.t(), non_neg_integer()) :: boolean()
  def slot_available?(%TimeSlot{} = slot, %PhotographerSchedule{} = schedule, buffer_minutes \\ @buffer_minutes) do
    not conflicts_with_shoots?(slot, schedule.existing_shoots, buffer_minutes) and
      not conflicts_with_calendar?(slot, schedule.calendar_blocks) and
      within_business_hours?(slot, schedule.business_hours)
  end

  @doc """
  Checks if a slot conflicts with any existing shoots.
  """
  @spec conflicts_with_shoots?(TimeSlot.t(), [map()], non_neg_integer()) :: boolean()
  def conflicts_with_shoots?(%TimeSlot{} = slot, existing_shoots, buffer_minutes) do
    buffer_seconds = buffer_minutes * 60

    Enum.any?(existing_shoots, fn shoot ->
      # Add buffer to both ends of the slot
      slot_start = time_to_seconds(slot.start_time) - buffer_seconds
      slot_end = time_to_seconds(slot.end_time) + buffer_seconds

      shoot_start = time_to_seconds(shoot.start_time)
      shoot_end = time_to_seconds(shoot.end_time)

      # Check for overlap
      overlaps?(slot_start, slot_end, shoot_start, shoot_end)
    end)
  end

  @doc """
  Checks if a slot conflicts with calendar blocks (busy periods).
  """
  @spec conflicts_with_calendar?(TimeSlot.t(), [map()]) :: boolean()
  def conflicts_with_calendar?(%TimeSlot{} = slot, calendar_blocks) do
    Enum.any?(calendar_blocks, fn block ->
      slot_start = time_to_seconds(slot.start_time)
      slot_end = time_to_seconds(slot.end_time)

      block_start = time_to_seconds(block.start_time)
      block_end = time_to_seconds(block.end_time)

      overlaps?(slot_start, slot_end, block_start, block_end)
    end)
  end

  @doc """
  Checks if a slot falls within business hours.
  """
  @spec within_business_hours?(TimeSlot.t(), {Time.t(), Time.t()}) :: boolean()
  def within_business_hours?(%TimeSlot{} = slot, {day_start, day_end}) do
    slot_start = time_to_seconds(slot.start_time)
    slot_end = time_to_seconds(slot.end_time)
    hours_start = time_to_seconds(day_start)
    hours_end = time_to_seconds(day_end)

    slot_start >= hours_start and slot_end <= hours_end
  end

  @doc """
  Calculates the gap between two time periods in minutes.
  Returns nil if periods overlap.
  """
  @spec gap_between(TimeSlot.t() | map(), TimeSlot.t() | map()) :: integer() | nil
  def gap_between(period1, period2) do
    p1_end = time_to_seconds(get_end_time(period1))
    p2_start = time_to_seconds(get_start_time(period2))

    cond do
      p2_start > p1_end ->
        # Period 2 is after period 1
        div(p2_start - p1_end, 60)

      true ->
        # Periods overlap or period 2 is before period 1
        p1_start = time_to_seconds(get_start_time(period1))
        p2_end = time_to_seconds(get_end_time(period2))

        if p1_start > p2_end do
          div(p1_start - p2_end, 60)
        else
          nil
        end
    end
  end

  @doc """
  Finds the nearest shoots before and after a given slot.
  Returns {previous_shoot | nil, next_shoot | nil}.
  """
  @spec find_adjacent_shoots(TimeSlot.t(), [map()]) :: {map() | nil, map() | nil}
  def find_adjacent_shoots(%TimeSlot{} = slot, existing_shoots) do
    slot_start = time_to_seconds(slot.start_time)
    slot_end = time_to_seconds(slot.end_time)

    previous =
      existing_shoots
      |> Enum.filter(fn shoot -> time_to_seconds(shoot.end_time) <= slot_start end)
      |> Enum.max_by(fn shoot -> time_to_seconds(shoot.end_time) end, fn -> nil end)

    next =
      existing_shoots
      |> Enum.filter(fn shoot -> time_to_seconds(shoot.start_time) >= slot_end end)
      |> Enum.min_by(fn shoot -> time_to_seconds(shoot.start_time) end, fn -> nil end)

    {previous, next}
  end

  # Private functions

  defp overlaps?(start1, end1, start2, end2) do
    # Two periods overlap if one starts before the other ends
    start1 < end2 and start2 < end1
  end

  defp enforce_max_shoots(slots, %PhotographerSchedule{} = schedule) do
    existing_count = length(schedule.existing_shoots)
    available_slots = schedule.max_shoots - existing_count

    if available_slots <= 0 do
      []
    else
      # Don't limit individual slots, but we could add warnings
      slots
    end
  end

  defp time_to_seconds(%Time{} = time) do
    {seconds, _microseconds} = Time.to_seconds_after_midnight(time)
    seconds
  end

  defp time_to_seconds(%DateTime{} = dt) do
    dt
    |> DateTime.to_time()
    |> time_to_seconds()
  end

  defp get_start_time(%TimeSlot{start_time: t}), do: t
  defp get_start_time(%{start_time: t}), do: t

  defp get_end_time(%TimeSlot{end_time: t}), do: t
  defp get_end_time(%{end_time: t}), do: t
end
