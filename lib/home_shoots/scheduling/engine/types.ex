defmodule HomeShoots.Scheduling.Engine.Types do
  @moduledoc """
  Type definitions for the scheduling engine.
  All types are structs with enforced keys for safety.
  """

  defmodule SlotRequest do
    @moduledoc """
    Request parameters for finding available slots.
    """
    @enforce_keys [:date, :territory_id, :duration_minutes]
    defstruct [
      :date,
      :territory_id,
      :duration_minutes,
      :property_location,
      booking_mode: :specific_time,
      time_preference: nil,
      photographer_id: nil,
      includes_twilight: false
    ]

    @type booking_mode ::
            :specific_time | :time_of_day | :anytime | :anytime_after_date

    @type time_preference :: :morning | :afternoon | :evening | nil

    @type t :: %__MODULE__{
            date: Date.t(),
            territory_id: String.t(),
            duration_minutes: pos_integer(),
            property_location: map() | nil,
            booking_mode: booking_mode(),
            time_preference: time_preference(),
            photographer_id: String.t() | nil,
            includes_twilight: boolean()
          }
  end

  defmodule TimeSlot do
    @moduledoc """
    A single time slot that could potentially be booked.
    """
    @enforce_keys [:start_time, :end_time, :date]
    defstruct [
      :start_time,
      :end_time,
      :date,
      :photographer_id,
      available: true,
      score: 0.0,
      ranking_factors: %{},
      twilight_window: nil
    ]

    @type t :: %__MODULE__{
            start_time: Time.t(),
            end_time: Time.t(),
            date: Date.t(),
            photographer_id: String.t() | nil,
            available: boolean(),
            score: float(),
            ranking_factors: map(),
            twilight_window: map() | nil
          }
  end

  defmodule PhotographerSchedule do
    @moduledoc """
    A photographer's schedule for a given day, including
    existing shoots and calendar blocks.
    """
    @enforce_keys [:photographer_id, :date]
    defstruct [
      :photographer_id,
      :date,
      business_hours: {~T[09:00:00], ~T[17:00:00]},
      existing_shoots: [],
      calendar_blocks: [],
      home_location: nil,
      max_shoots: 8,
      preferred_start_time: ~T[09:00:00]
    ]

    @type t :: %__MODULE__{
            photographer_id: String.t(),
            date: Date.t(),
            business_hours: {Time.t(), Time.t()},
            existing_shoots: [map()],
            calendar_blocks: [map()],
            home_location: map() | nil,
            max_shoots: pos_integer(),
            preferred_start_time: Time.t()
          }
  end

  defmodule SchedulingContext do
    @moduledoc """
    Context data passed through the scheduling pipeline.
    Contains all external data needed for scheduling decisions.
    """
    defstruct photographers: [],
              territory: nil,
              travel_times: %{},
              sun_times: nil,
              current_time: nil

    @type t :: %__MODULE__{
            photographers: [PhotographerSchedule.t()],
            territory: map() | nil,
            travel_times: map(),
            sun_times: map() | nil,
            current_time: DateTime.t() | nil
          }
  end

  defmodule SlotResult do
    @moduledoc """
    Result of the scheduling engine containing ranked available slots.
    """
    defstruct slots: [],
              photographer_slots: %{},
              best_slot: nil,
              request: nil,
              context: nil

    @type t :: %__MODULE__{
            slots: [TimeSlot.t()],
            photographer_slots: %{String.t() => [TimeSlot.t()]},
            best_slot: TimeSlot.t() | nil,
            request: SlotRequest.t() | nil,
            context: SchedulingContext.t() | nil
          }
  end
end
