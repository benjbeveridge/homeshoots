defmodule HomeShoots.Scheduling.Engine.SlotGeneratorTest do
  use ExUnit.Case, async: true

  alias HomeShoots.Scheduling.Engine.SlotGenerator
  alias HomeShoots.Scheduling.Engine.Types.{SlotRequest, TimeSlot, PhotographerSchedule}

  describe "generate_slots/2" do
    test "generates slots at 15-minute increments" do
      schedule = build_schedule()
      request = build_request(duration_minutes: 60)

      slots = SlotGenerator.generate_slots(schedule, request)

      # All slots should start at 15-minute boundaries
      Enum.each(slots, fn slot ->
        assert rem(slot.start_time.minute, 15) == 0
      end)

      # Check intervals between slots
      slots
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.each(fn [slot1, slot2] ->
        diff = Time.diff(slot2.start_time, slot1.start_time, :minute)
        assert diff == 15
      end)
    end

    test "respects business hours" do
      schedule = build_schedule(business_hours: {~T[10:00:00], ~T[14:00:00]})
      request = build_request(duration_minutes: 60)

      slots = SlotGenerator.generate_slots(schedule, request)

      Enum.each(slots, fn slot ->
        assert Time.compare(slot.start_time, ~T[10:00:00]) != :lt
        assert Time.compare(slot.end_time, ~T[14:00:00]) != :gt
      end)
    end

    test "respects duration - last slot ends before business hours end" do
      schedule = build_schedule(business_hours: {~T[09:00:00], ~T[12:00:00]})
      request = build_request(duration_minutes: 90)

      slots = SlotGenerator.generate_slots(schedule, request)
      last_slot = List.last(slots)

      # 90-minute shoot starting at latest possible time should end at or before 12:00
      assert Time.compare(last_slot.end_time, ~T[12:00:00]) != :gt
      # Latest start should be 10:30 for a 90-minute shoot ending at 12:00
      assert Time.compare(last_slot.start_time, ~T[10:30:00]) != :gt
    end

    test "returns empty list if duration exceeds business hours" do
      schedule = build_schedule(business_hours: {~T[10:00:00], ~T[11:00:00]})
      request = build_request(duration_minutes: 90)

      slots = SlotGenerator.generate_slots(schedule, request)
      assert slots == []
    end

    test "includes photographer_id in generated slots" do
      schedule = build_schedule(photographer_id: "photo-123")
      request = build_request()

      slots = SlotGenerator.generate_slots(schedule, request)

      Enum.each(slots, fn slot ->
        assert slot.photographer_id == "photo-123"
      end)
    end
  end

  describe "filter_by_booking_mode/2" do
    test "specific_time mode returns all slots" do
      slots = generate_test_slots()
      request = build_request(booking_mode: :specific_time)

      filtered = SlotGenerator.filter_by_booking_mode(slots, request)
      assert length(filtered) == length(slots)
    end

    test "anytime mode returns all slots" do
      slots = generate_test_slots()
      request = build_request(booking_mode: :anytime)

      filtered = SlotGenerator.filter_by_booking_mode(slots, request)
      assert length(filtered) == length(slots)
    end

    test "time_of_day morning filters to morning slots only" do
      slots = generate_test_slots()
      request = build_request(booking_mode: :time_of_day, time_preference: :morning)

      filtered = SlotGenerator.filter_by_booking_mode(slots, request)

      Enum.each(filtered, fn slot ->
        assert slot.start_time.hour >= 8 and slot.start_time.hour < 12
      end)
    end

    test "time_of_day afternoon filters to afternoon slots only" do
      slots = generate_test_slots()
      request = build_request(booking_mode: :time_of_day, time_preference: :afternoon)

      filtered = SlotGenerator.filter_by_booking_mode(slots, request)

      Enum.each(filtered, fn slot ->
        assert slot.start_time.hour >= 12 and slot.start_time.hour < 17
      end)
    end

    test "time_of_day evening filters to evening slots only" do
      slots = generate_test_slots()
      request = build_request(booking_mode: :time_of_day, time_preference: :evening)

      filtered = SlotGenerator.filter_by_booking_mode(slots, request)

      Enum.each(filtered, fn slot ->
        assert slot.start_time.hour >= 17
      end)
    end
  end

  describe "time_of_day_range/1" do
    test "returns correct ranges" do
      assert SlotGenerator.time_of_day_range(:morning) == {~T[08:00:00], ~T[12:00:00]}
      assert SlotGenerator.time_of_day_range(:afternoon) == {~T[12:00:00], ~T[17:00:00]}
      assert SlotGenerator.time_of_day_range(:evening) == {~T[17:00:00], ~T[20:00:00]}
    end
  end

  describe "generate_twilight_slots/4" do
    test "generates slots around twilight window" do
      twilight_window = %{
        start_time: ~T[18:00:00],
        end_time: ~T[20:00:00],
        optimal_time: ~T[19:00:00]
      }

      slots = SlotGenerator.generate_twilight_slots(
        ~D[2024-06-15],
        twilight_window,
        60,
        "photo-123"
      )

      assert length(slots) > 0

      Enum.each(slots, fn slot ->
        # Slots should be in the late afternoon/evening
        assert slot.start_time.hour >= 14
        assert slot.twilight_window == twilight_window
      end)
    end
  end

  # Helper functions

  defp build_schedule(opts \\ []) do
    %PhotographerSchedule{
      photographer_id: opts[:photographer_id] || "photo-1",
      date: opts[:date] || ~D[2024-06-15],
      business_hours: opts[:business_hours] || {~T[09:00:00], ~T[17:00:00]},
      existing_shoots: opts[:existing_shoots] || [],
      calendar_blocks: opts[:calendar_blocks] || [],
      home_location: opts[:home_location],
      max_shoots: opts[:max_shoots] || 8,
      preferred_start_time: opts[:preferred_start_time] || ~T[09:00:00]
    }
  end

  defp build_request(opts \\ []) do
    %SlotRequest{
      date: opts[:date] || ~D[2024-06-15],
      territory_id: opts[:territory_id] || "salt-lake-city",
      duration_minutes: opts[:duration_minutes] || 60,
      property_location: opts[:property_location],
      booking_mode: opts[:booking_mode] || :specific_time,
      time_preference: opts[:time_preference],
      photographer_id: opts[:photographer_id],
      includes_twilight: opts[:includes_twilight] || false
    }
  end

  defp generate_test_slots do
    # Generate slots from 8 AM to 8 PM for testing
    SlotGenerator.generate_slots_in_range(
      ~D[2024-06-15],
      ~T[08:00:00],
      ~T[20:00:00],
      60,
      "photo-1"
    )
  end
end
