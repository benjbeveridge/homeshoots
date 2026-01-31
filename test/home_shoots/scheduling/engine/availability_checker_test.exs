defmodule HomeShoots.Scheduling.Engine.AvailabilityCheckerTest do
  use ExUnit.Case, async: true

  alias HomeShoots.Scheduling.Engine.AvailabilityChecker
  alias HomeShoots.Scheduling.Engine.Types.{TimeSlot, PhotographerSchedule}

  describe "filter_available/3" do
    test "filters out slots that conflict with existing shoots" do
      schedule = build_schedule(
        existing_shoots: [
          %{start_time: ~T[10:00:00], end_time: ~T[11:00:00]}
        ]
      )

      slots = [
        build_slot(~T[09:00:00], ~T[10:00:00]),  # Available - ends before shoot
        build_slot(~T[09:30:00], ~T[10:30:00]),  # Conflicts - overlaps
        build_slot(~T[10:00:00], ~T[11:00:00]),  # Conflicts - same time
        build_slot(~T[10:30:00], ~T[11:30:00]),  # Conflicts - overlaps
        build_slot(~T[11:00:00], ~T[12:00:00])   # Available - starts after shoot
      ]

      available = AvailabilityChecker.filter_available(slots, schedule, buffer_minutes: 0)

      assert length(available) == 2
      assert Enum.any?(available, &(&1.start_time == ~T[09:00:00]))
      assert Enum.any?(available, &(&1.start_time == ~T[11:00:00]))
    end

    test "applies buffer time around existing shoots" do
      schedule = build_schedule(
        business_hours: {~T[08:00:00], ~T[18:00:00]},  # Extended hours for this test
        existing_shoots: [
          %{start_time: ~T[10:00:00], end_time: ~T[11:00:00]}
        ]
      )

      slots = [
        build_slot(~T[08:30:00], ~T[09:30:00]),  # Available - ends 30 min before shoot
        build_slot(~T[09:00:00], ~T[10:00:00]),  # Conflicts with 15-min buffer on slot end
        build_slot(~T[11:00:00], ~T[12:00:00]),  # Conflicts with 15-min buffer on slot start
        build_slot(~T[11:15:00], ~T[12:15:00])   # Available - starts 15 min after shoot
      ]

      available = AvailabilityChecker.filter_available(slots, schedule, buffer_minutes: 15)

      assert length(available) == 2
      assert Enum.any?(available, &(&1.start_time == ~T[08:30:00]))
      assert Enum.any?(available, &(&1.start_time == ~T[11:15:00]))
    end

    test "filters out slots that conflict with calendar blocks" do
      schedule = build_schedule(
        calendar_blocks: [
          %{start_time: ~T[14:00:00], end_time: ~T[15:00:00]}
        ]
      )

      slots = [
        build_slot(~T[13:00:00], ~T[14:00:00]),  # Available
        build_slot(~T[13:30:00], ~T[14:30:00]),  # Conflicts
        build_slot(~T[14:00:00], ~T[15:00:00]),  # Conflicts
        build_slot(~T[15:00:00], ~T[16:00:00])   # Available
      ]

      available = AvailabilityChecker.filter_available(slots, schedule, buffer_minutes: 0)

      assert length(available) == 2
    end
  end

  describe "slot_available?/3" do
    test "returns true for available slot" do
      schedule = build_schedule()
      slot = build_slot(~T[10:00:00], ~T[11:00:00])

      assert AvailabilityChecker.slot_available?(slot, schedule)
    end

    test "returns false for slot outside business hours" do
      schedule = build_schedule(business_hours: {~T[09:00:00], ~T[17:00:00]})
      slot = build_slot(~T[17:30:00], ~T[18:30:00])

      refute AvailabilityChecker.slot_available?(slot, schedule)
    end

    test "returns false for slot conflicting with existing shoot" do
      schedule = build_schedule(
        existing_shoots: [%{start_time: ~T[10:00:00], end_time: ~T[11:00:00]}]
      )
      slot = build_slot(~T[10:30:00], ~T[11:30:00])

      refute AvailabilityChecker.slot_available?(slot, schedule)
    end
  end

  describe "conflicts_with_shoots?/3" do
    test "detects overlapping shoots" do
      slot = build_slot(~T[10:00:00], ~T[11:00:00])
      shoots = [%{start_time: ~T[10:30:00], end_time: ~T[11:30:00]}]

      assert AvailabilityChecker.conflicts_with_shoots?(slot, shoots, 0)
    end

    test "no conflict when shoots don't overlap" do
      slot = build_slot(~T[10:00:00], ~T[11:00:00])
      shoots = [%{start_time: ~T[12:00:00], end_time: ~T[13:00:00]}]

      refute AvailabilityChecker.conflicts_with_shoots?(slot, shoots, 0)
    end

    test "applies buffer time" do
      slot = build_slot(~T[11:00:00], ~T[12:00:00])
      shoots = [%{start_time: ~T[10:00:00], end_time: ~T[10:50:00]}]

      # Without buffer: no conflict
      refute AvailabilityChecker.conflicts_with_shoots?(slot, shoots, 0)

      # With 15-min buffer: conflicts
      assert AvailabilityChecker.conflicts_with_shoots?(slot, shoots, 15)
    end
  end

  describe "within_business_hours?/2" do
    test "returns true when slot is within hours" do
      slot = build_slot(~T[10:00:00], ~T[11:00:00])
      assert AvailabilityChecker.within_business_hours?(slot, {~T[09:00:00], ~T[17:00:00]})
    end

    test "returns false when slot starts before hours" do
      slot = build_slot(~T[08:00:00], ~T[09:00:00])
      refute AvailabilityChecker.within_business_hours?(slot, {~T[09:00:00], ~T[17:00:00]})
    end

    test "returns false when slot ends after hours" do
      slot = build_slot(~T[16:30:00], ~T[17:30:00])
      refute AvailabilityChecker.within_business_hours?(slot, {~T[09:00:00], ~T[17:00:00]})
    end
  end

  describe "gap_between/2" do
    test "calculates gap between non-overlapping periods" do
      period1 = %{start_time: ~T[09:00:00], end_time: ~T[10:00:00]}
      period2 = %{start_time: ~T[10:30:00], end_time: ~T[11:30:00]}

      assert AvailabilityChecker.gap_between(period1, period2) == 30
    end

    test "returns nil for overlapping periods" do
      period1 = %{start_time: ~T[09:00:00], end_time: ~T[10:30:00]}
      period2 = %{start_time: ~T[10:00:00], end_time: ~T[11:00:00]}

      assert AvailabilityChecker.gap_between(period1, period2) == nil
    end

    test "calculates gap when period2 is before period1" do
      period1 = %{start_time: ~T[11:00:00], end_time: ~T[12:00:00]}
      period2 = %{start_time: ~T[09:00:00], end_time: ~T[10:00:00]}

      assert AvailabilityChecker.gap_between(period1, period2) == 60
    end
  end

  describe "find_adjacent_shoots/2" do
    test "finds previous and next shoots" do
      slot = build_slot(~T[12:00:00], ~T[13:00:00])
      shoots = [
        %{id: "1", start_time: ~T[09:00:00], end_time: ~T[10:00:00]},
        %{id: "2", start_time: ~T[10:30:00], end_time: ~T[11:30:00]},
        %{id: "3", start_time: ~T[14:00:00], end_time: ~T[15:00:00]},
        %{id: "4", start_time: ~T[16:00:00], end_time: ~T[17:00:00]}
      ]

      {prev, next} = AvailabilityChecker.find_adjacent_shoots(slot, shoots)

      assert prev.id == "2"  # Most recent before slot
      assert next.id == "3"  # Soonest after slot
    end

    test "returns nil when no previous shoot" do
      slot = build_slot(~T[09:00:00], ~T[10:00:00])
      shoots = [
        %{id: "1", start_time: ~T[11:00:00], end_time: ~T[12:00:00]}
      ]

      {prev, next} = AvailabilityChecker.find_adjacent_shoots(slot, shoots)

      assert prev == nil
      assert next.id == "1"
    end

    test "returns nil when no next shoot" do
      slot = build_slot(~T[15:00:00], ~T[16:00:00])
      shoots = [
        %{id: "1", start_time: ~T[10:00:00], end_time: ~T[11:00:00]}
      ]

      {prev, next} = AvailabilityChecker.find_adjacent_shoots(slot, shoots)

      assert prev.id == "1"
      assert next == nil
    end

    test "returns nil for both when no shoots" do
      slot = build_slot(~T[12:00:00], ~T[13:00:00])

      {prev, next} = AvailabilityChecker.find_adjacent_shoots(slot, [])

      assert prev == nil
      assert next == nil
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

  defp build_slot(start_time, end_time, opts \\ []) do
    %TimeSlot{
      start_time: start_time,
      end_time: end_time,
      date: opts[:date] || ~D[2024-06-15],
      photographer_id: opts[:photographer_id] || "photo-1",
      available: true,
      score: 0.0,
      ranking_factors: %{}
    }
  end
end
