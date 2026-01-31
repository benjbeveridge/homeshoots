defmodule HomeShoots.Scheduling.Shoot do
  @moduledoc """
  A scheduled photography appointment.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.Company

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "shoots" do
    belongs_to :company, Company
    belongs_to :order, HomeShoots.Commerce.Order
    belongs_to :photographer, HomeShoots.Accounts.Photographer
    belongs_to :territory, HomeShoots.Scheduling.Territory
    belongs_to :rescheduled_from, __MODULE__

    field :scheduled_date, :date
    field :scheduled_time, :time
    field :scheduled_at, :utc_datetime
    field :duration_minutes, :integer
    field :address, :string
    field :latitude, :decimal
    field :longitude, :decimal
    field :booking_mode, :string
    field :flexibility_constraint, :map
    field :is_twilight, :boolean, default: false
    field :sunset_time, :time
    field :twilight_window_start, :time
    field :twilight_window_end, :time
    field :status, :string, default: "unscheduled"
    field :confirmation_sent_at, :utc_datetime
    field :confirmed_at, :utc_datetime
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime
    field :cancelled_at, :utc_datetime
    field :cancellation_reason, :string
    field :reschedule_count, :integer, default: 0
    field :assignment_explanation, :map
    field :google_calendar_event_id, :string

    has_many :assignments, HomeShoots.Scheduling.Assignment
    has_many :mileage_logs, HomeShoots.Operations.MileageLog

    timestamps(type: :utc_datetime)
  end

  @booking_modes ~w(exact_time time_of_day after_time anytime anytime_after_date)
  @statuses ~w(unscheduled scheduled confirmed in_progress completed cancelled rescheduled)

  def booking_modes, do: @booking_modes
  def statuses, do: @statuses

  @required_fields ~w(company_id order_id territory_id duration_minutes address latitude longitude booking_mode)a
  @optional_fields ~w(photographer_id scheduled_date scheduled_time scheduled_at
                      flexibility_constraint is_twilight sunset_time twilight_window_start
                      twilight_window_end status confirmation_sent_at confirmed_at
                      started_at completed_at cancelled_at cancellation_reason
                      rescheduled_from_id reschedule_count assignment_explanation
                      google_calendar_event_id)a

  @doc false
  def changeset(shoot, attrs) do
    shoot
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:booking_mode, @booking_modes)
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:duration_minutes, greater_than: 0)
    |> unique_constraint(:order_id)
  end

  @doc """
  Changeset for scheduling a shoot.
  """
  def schedule_changeset(shoot, attrs) do
    shoot
    |> cast(attrs, [:photographer_id, :scheduled_date, :scheduled_time, :scheduled_at, :assignment_explanation])
    |> validate_required([:photographer_id, :scheduled_date, :scheduled_time])
    |> put_change(:status, "scheduled")
  end

  @doc """
  Returns true if the shoot is flexible (can be auto-reassigned).
  """
  def flexible?(%__MODULE__{booking_mode: mode}) when mode in ~w(anytime anytime_after_date), do: true
  def flexible?(_), do: false
end
