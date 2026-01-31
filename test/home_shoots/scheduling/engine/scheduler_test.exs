defmodule HomeShoots.Scheduling.Engine.SchedulerTest do
  use ExUnit.Case, async: true

  alias HomeShoots.Scheduling.Engine.Scheduler
  alias HomeShoots.Scheduling.Engine.Types.{
    SlotRequest,
    PhotographerSchedule,
    SchedulingContext,
    SlotResult
  }

  describe "find_slots/2" do
    test "returns available slots for a basic request" do
      request = build_request()
      context = build_context()

      assert {:ok, %SlotResult{} = result} = Scheduler.find_slots(request, context)

      assert length(result.slots) > 0
      assert result.best_slot != nil
      assert result.request == request
    end

    test "returns slots sorted by score (best first)" do
      request = build_request()
      context = build_context()

      {:ok, result} = Scheduler.find_slots(request, context)

      # Verify slots are sorted descending by score
      scores = Enum.map(result.slots, & &1.score)
      assert scores == Enum.sort(scores, :desc)
    end

    test "filters slots by time_of_day preference" do
      request = build_request(
        booking_mode: :time_of_day,
        time_preference: :morning
      )
      context = build_context()

      {:ok, result} = Scheduler.find_slots(request, context)

      Enum.each(result.slots, fn slot ->
        assert slot.start_time.hour >= 8 and slot.start_time.hour < 12
      end)
    end

    test "respects existing shoots when finding available slots" do
      request = build_request()
      context = build_context(
        photographers: [
          build_schedule(
            existing_shoots: [
              %{start_time: ~T[10:00:00], end_time: ~T[11:00:00]},
              %{start_time: ~T[14:00:00], end_time: ~T[15:00:00]}
            ]
          )
        ]
      )

      {:ok, result} = Scheduler.find_slots(request, context)

      # No slot should overlap with existing shoots (with buffer)
      Enum.each(result.slots, fn slot ->
        refute overlaps?(slot, ~T[10:00:00], ~T[11:00:00])
        refute overlaps?(slot, ~T[14:00:00], ~T[15:00:00])
      end)
    end

    test "returns error when no photographers available" do
      request = build_request()
      context = build_context(photographers: [])

      assert {:error, :no_photographers_available} = Scheduler.find_slots(request, context)
    end

    test "returns error for invalid duration" do
      request = build_request(duration_minutes: 0)
      context = build_context()

      assert {:error, :invalid_duration} = Scheduler.find_slots(request, context)
    end

    test "filters to specific photographer when requested" do
      request = build_request(photographer_id: "photo-2")
      context = build_context(
        photographers: [
          build_schedule(photographer_id: "photo-1"),
          build_schedule(photographer_id: "photo-2")
        ]
      )

      {:ok, result} = Scheduler.find_slots(request, context)

      # All slots should be for photo-2
      Enum.each(result.slots, fn slot ->
        assert slot.photographer_id == "photo-2"
      end)

      # Only photo-2 should be in photographer_slots
      assert Map.keys(result.photographer_slots) == ["photo-2"]
    end

    test "returns slots from multiple photographers" do
      request = build_request()
      context = build_context(
        photographers: [
          build_schedule(photographer_id: "photo-1"),
          build_schedule(photographer_id: "photo-2"),
          build_schedule(photographer_id: "photo-3")
        ]
      )

      {:ok, result} = Scheduler.find_slots(request, context)

      photographer_ids = result.slots |> Enum.map(& &1.photographer_id) |> Enum.uniq()
      assert length(photographer_ids) == 3
    end
  end

  describe "find_photographer_slots/3" do
    test "generates and ranks slots for a photographer" do
      schedule = build_schedule()
      request = build_request()
      context = build_context()

      slots = Scheduler.find_photographer_slots(schedule, request, context)

      assert length(slots) > 0

      # All slots should have scores
      Enum.each(slots, fn slot ->
        assert slot.score > 0
        assert map_size(slot.ranking_factors) > 0
      end)
    end
  end

  describe "validate_slot/2" do
    test "returns :ok for available slot" do
      slot = build_slot(~T[10:00:00], ~T[11:00:00])
      schedule = build_schedule()

      assert :ok = Scheduler.validate_slot(slot, schedule)
    end

    test "returns error when slot conflicts with existing shoot" do
      slot = build_slot(~T[10:00:00], ~T[11:00:00])
      schedule = build_schedule(
        existing_shoots: [%{start_time: ~T[10:30:00], end_time: ~T[11:30:00]}]
      )

      assert {:error, :slot_no_longer_available} = Scheduler.validate_slot(slot, schedule)
    end

    test "returns error when max shoots reached" do
      slot = build_slot(~T[10:00:00], ~T[11:00:00])
      schedule = build_schedule(
        max_shoots: 2,
        existing_shoots: [
          %{start_time: ~T[09:00:00], end_time: ~T[09:30:00]},
          %{start_time: ~T[14:00:00], end_time: ~T[15:00:00]}
        ]
      )

      assert {:error, :max_shoots_reached} = Scheduler.validate_slot(slot, schedule)
    end
  end

  describe "group_slots_by_period/1" do
    test "groups slots into morning, afternoon, evening" do
      slots = [
        build_slot(~T[09:00:00], ~T[10:00:00]),
        build_slot(~T[10:00:00], ~T[11:00:00]),
        build_slot(~T[13:00:00], ~T[14:00:00]),
        build_slot(~T[15:00:00], ~T[16:00:00]),
        build_slot(~T[18:00:00], ~T[19:00:00])
      ]

      grouped = Scheduler.group_slots_by_period(slots)

      assert length(grouped[:morning]) == 2
      assert length(grouped[:afternoon]) == 2
      assert length(grouped[:evening]) == 1
    end
  end

  describe "best_slots_by_period/1" do
    test "returns the highest-scored slot for each period" do
      slots = [
        build_slot(~T[09:00:00], ~T[10:00:00], score: 0.5),
        build_slot(~T[10:00:00], ~T[11:00:00], score: 0.8),
        build_slot(~T[13:00:00], ~T[14:00:00], score: 0.7),
        build_slot(~T[15:00:00], ~T[16:00:00], score: 0.6)
      ]

      best = Scheduler.best_slots_by_period(slots)

      assert best[:morning].score == 0.8
      assert best[:afternoon].score == 0.7
    end
  end

  # Helper functions

  defp build_request(opts \\ []) do
    %SlotRequest{
      date: opts[:date] || ~D[2024-06-15],
      territory_id: opts[:territory_id] || "salt-lake-city",
      duration_minutes: opts[:duration_minutes] || 60,
      property_location: opts[:property_location] || %{lat: 40.7608, lng: -111.8910},
      booking_mode: opts[:booking_mode] || :specific_time,
      time_preference: opts[:time_preference],
      photographer_id: opts[:photographer_id],
      includes_twilight: opts[:includes_twilight] || false
    }
  end

  defp build_context(opts \\ []) do
    %SchedulingContext{
      photographers: opts[:photographers] || [build_schedule()],
      territory: opts[:territory] || %{id: "salt-lake-city", name: "Salt Lake City"},
      travel_times: opts[:travel_times] || %{},
      sun_times: opts[:sun_times],
      current_time: opts[:current_time]
    }
  end

  defp build_schedule(opts \\ []) do
    %PhotographerSchedule{
      photographer_id: opts[:photographer_id] || "photo-1",
      date: opts[:date] || ~D[2024-06-15],
      business_hours: opts[:business_hours] || {~T[09:00:00], ~T[17:00:00]},
      existing_shoots: opts[:existing_shoots] || [],
      calendar_blocks: opts[:calendar_blocks] || [],
      home_location: opts[:home_location] || %{lat: 40.7500, lng: -111.8800},
      max_shoots: opts[:max_shoots] || 8,
      preferred_start_time: opts[:preferred_start_time] || ~T[09:00:00]
    }
  end

  defp build_slot(start_time, end_time, opts \\ []) do
    %HomeShoots.Scheduling.Engine.Types.TimeSlot{
      start_time: start_time,
      end_time: end_time,
      date: opts[:date] || ~D[2024-06-15],
      photographer_id: opts[:photographer_id] || "photo-1",
      available: true,
      score: opts[:score] || 0.5,
      ranking_factors: %{}
    }
  end

  defp overlaps?(slot, block_start, block_end) do
    slot_start = time_to_seconds(slot.start_time)
    slot_end = time_to_seconds(slot.end_time)
    block_start_s = time_to_seconds(block_start)
    block_end_s = time_to_seconds(block_end)

    slot_start < block_end_s and block_start_s < slot_end
  end

  defp time_to_seconds(time) do
    {seconds, _} = Time.to_seconds_after_midnight(time)
    seconds
  end
end
