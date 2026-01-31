defmodule HomeShoots.Accounts.Photographer do
  @moduledoc """
  Schema for photographer profiles.
  Links to a User with role "photographer".
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias HomeShoots.Accounts.{User, Company}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "photographers" do
    belongs_to :company, Company
    belongs_to :user, User
    field :hourly_rate, :decimal
    field :per_mile_rate, :decimal
    field :vehicle_type, :string
    field :equipment_notes, :string
    field :max_daily_shoots, :integer, default: 8
    field :preferred_start_time, :time, default: ~T[09:00:00]
    field :google_calendar_id, :string
    field :google_refresh_token, :string
    field :google_token_expires_at, :utc_datetime
    field :business_hours, :map, default: %{}
    field :active, :boolean, default: true

    has_many :photographer_territories, HomeShoots.Scheduling.PhotographerTerritory
    has_many :territories, through: [:photographer_territories, :territory]
    has_many :shoots, HomeShoots.Scheduling.Shoot
    has_many :assignments, HomeShoots.Scheduling.Assignment
    has_many :mileage_logs, HomeShoots.Operations.MileageLog

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(company_id user_id hourly_rate per_mile_rate)a
  @optional_fields ~w(vehicle_type equipment_notes max_daily_shoots preferred_start_time
                      google_calendar_id google_refresh_token google_token_expires_at
                      business_hours active)a

  @doc false
  def changeset(photographer, attrs) do
    photographer
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:hourly_rate, greater_than: 0)
    |> validate_number(:per_mile_rate, greater_than_or_equal_to: 0)
    |> validate_number(:max_daily_shoots, greater_than: 0)
    |> unique_constraint(:user_id)
  end

  @doc """
  Changeset for Google Calendar OAuth tokens.
  """
  def google_oauth_changeset(photographer, attrs) do
    photographer
    |> cast(attrs, [:google_calendar_id, :google_refresh_token, :google_token_expires_at])
    |> validate_required([:google_refresh_token])
  end

  @doc """
  Default business hours for a new photographer.
  """
  def default_business_hours do
    %{
      "monday" => %{"start" => "09:00", "end" => "17:00"},
      "tuesday" => %{"start" => "09:00", "end" => "17:00"},
      "wednesday" => %{"start" => "09:00", "end" => "17:00"},
      "thursday" => %{"start" => "09:00", "end" => "17:00"},
      "friday" => %{"start" => "09:00", "end" => "17:00"},
      "saturday" => nil,
      "sunday" => nil
    }
  end
end
