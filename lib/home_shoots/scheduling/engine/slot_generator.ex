defmodule HomeShoots.Scheduling.Engine.SlotGenerator do
  @moduledoc """
  Generates potential time slots based on business hours and booking mode.
  Pure functions only - no side effects.
  """

  alias HomeShoots.Scheduling.Engine.Types.{SlotRequest, TimeSlot, PhotographerSchedule}

  @slot_increment_minutes 15

  @doc """
  Generates all potential slots for a photographer's day.
  Does not check availability - just generates the raw slot grid.
  """
  @spec generate_slots(PhotographerSchedule.t(), SlotRequest.t()) :: [TimeSlot.t()]
  def generate_slots(%PhotographerSchedule{} = schedule, %SlotRequest{} = request) do
    {day_start, day_end} = schedule.business_hours
    duration = request.duration_minutes

    # Generate slots at 15-minute increments
    generate_slots_in_range(
      schedule.date,
      day_start,
      day_end,
      duration,
      schedule.photographer_id
    )
    |> filter_by_booking_mode(request)
  end

  @doc """
  Generates slots within a specific time range.
  """
  @spec generate_slots_in_range(
          Date.t(),
          Time.t(),
          Time.t(),
          pos_integer(),
          String.t() | nil
        ) :: [TimeSlot.t()]
  def generate_slots_in_range(date, start_time, end_time, duration_minutes, photographer_id \\ nil) do
    start_seconds = time_to_seconds(start_time)
    end_seconds = time_to_seconds(end_time)
    duration_seconds = duration_minutes * 60
    increment_seconds = @slot_increment_minutes * 60

    # Calculate the latest possible start time
    latest_start = end_seconds - duration_seconds

    if latest_start < start_seconds do
      # Duration longer than available window
      []
    else
      start_seconds
      |> Stream.iterate(&(&1 + increment_seconds))
      |> Stream.take_while(&(&1 <= latest_start))
      |> Enum.map(fn slot_start ->
        slot_end = slot_start + duration_seconds

        %TimeSlot{
          date: date,
          start_time: seconds_to_time(slot_start),
          end_time: seconds_to_time(slot_end),
          photographer_id: photographer_id,
          available: true,
          score: 0.0,
          ranking_factors: %{}
        }
      end)
    end
  end

  @doc """
  Filters slots based on booking mode and time preference.
  """
  @spec filter_by_booking_mode([TimeSlot.t()], SlotRequest.t()) :: [TimeSlot.t()]
  def filter_by_booking_mode(slots, %SlotRequest{booking_mode: :specific_time}), do: slots

  def filter_by_booking_mode(slots, %SlotRequest{booking_mode: :anytime}), do: slots

  def filter_by_booking_mode(slots, %SlotRequest{booking_mode: :anytime_after_date}), do: slots

  def filter_by_booking_mode(slots, %SlotRequest{
        booking_mode: :time_of_day,
        time_preference: preference
      }) do
    {range_start, range_end} = time_of_day_range(preference)

    Enum.filter(slots, fn slot ->
      slot_start_seconds = time_to_seconds(slot.start_time)
      range_start_seconds = time_to_seconds(range_start)
      range_end_seconds = time_to_seconds(range_end)

      slot_start_seconds >= range_start_seconds and slot_start_seconds < range_end_seconds
    end)
  end

  @doc """
  Returns the time range for a time-of-day preference.
  """
  @spec time_of_day_range(atom()) :: {Time.t(), Time.t()}
  def time_of_day_range(:morning), do: {~T[08:00:00], ~T[12:00:00]}
  def time_of_day_range(:afternoon), do: {~T[12:00:00], ~T[17:00:00]}
  def time_of_day_range(:evening), do: {~T[17:00:00], ~T[20:00:00]}
  def time_of_day_range(_), do: {~T[08:00:00], ~T[20:00:00]}

  @doc """
  Generates twilight-specific slots based on sunset time.
  """
  @spec generate_twilight_slots(Date.t(), map(), pos_integer(), String.t() | nil) :: [TimeSlot.t()]
  def generate_twilight_slots(date, twilight_window, duration_minutes, photographer_id \\ nil) do
    %{start_time: window_start, end_time: window_end, optimal_time: optimal} = twilight_window

    # Generate slots that allow the shoot to capture twilight
    # Shoot should start so that it ends during or just after optimal twilight
    shoot_duration_seconds = duration_minutes * 60

    # Calculate the ideal start time (ends at optimal twilight time)
    _optimal_start_seconds = time_to_seconds(optimal) - shoot_duration_seconds
    window_start_seconds = time_to_seconds(window_start) - shoot_duration_seconds
    window_end_seconds = time_to_seconds(window_end)

    # Clamp to reasonable bounds
    earliest_start = max(window_start_seconds, 14 * 3600)  # Not before 2 PM
    latest_start = window_end_seconds - shoot_duration_seconds

    if latest_start < earliest_start do
      []
    else
      earliest_start
      |> Stream.iterate(&(&1 + @slot_increment_minutes * 60))
      |> Stream.take_while(&(&1 <= latest_start))
      |> Enum.map(fn slot_start ->
        slot_end = slot_start + shoot_duration_seconds

        %TimeSlot{
          date: date,
          start_time: seconds_to_time(slot_start),
          end_time: seconds_to_time(slot_end),
          photographer_id: photographer_id,
          available: true,
          score: 0.0,
          ranking_factors: %{},
          twilight_window: twilight_window
        }
      end)
    end
  end

  # Helper functions

  defp time_to_seconds(%Time{} = time) do
    {seconds, _microseconds} = Time.to_seconds_after_midnight(time)
    seconds
  end

  defp seconds_to_time(seconds) when seconds >= 0 and seconds < 86400 do
    Time.from_seconds_after_midnight(seconds)
  end

  defp seconds_to_time(seconds) when seconds >= 86400 do
    # Wrap around if past midnight
    Time.from_seconds_after_midnight(rem(seconds, 86400))
  end

  defp seconds_to_time(seconds) when seconds < 0 do
    Time.from_seconds_after_midnight(0)
  end
end
