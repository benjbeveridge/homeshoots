defmodule HomeShoots.Adapters.CalendarAdapter do
  @moduledoc """
  Behaviour for calendar integrations (Google Calendar, etc).

  Provides a contract for:
  - Fetching busy periods from a photographer's calendar
  - Creating/updating calendar events for shoots
  - Deleting calendar events
  """

  @type event :: %{
          id: String.t(),
          summary: String.t(),
          start_time: DateTime.t(),
          end_time: DateTime.t(),
          location: String.t() | nil,
          description: String.t() | nil
        }

  @type busy_period :: %{
          start_time: DateTime.t(),
          end_time: DateTime.t()
        }

  @type date_range :: {Date.t(), Date.t()}

  @doc """
  Fetches busy periods from a calendar for a given date range.
  Returns a list of time periods when the calendar owner is busy.
  """
  @callback get_busy_periods(
              calendar_id :: String.t(),
              date_range :: date_range(),
              opts :: keyword()
            ) :: {:ok, [busy_period()]} | {:error, term()}

  @doc """
  Creates a new calendar event.
  Returns the created event with its ID.
  """
  @callback create_event(
              calendar_id :: String.t(),
              event :: map(),
              opts :: keyword()
            ) :: {:ok, event()} | {:error, term()}

  @doc """
  Updates an existing calendar event.
  """
  @callback update_event(
              calendar_id :: String.t(),
              event_id :: String.t(),
              event :: map(),
              opts :: keyword()
            ) :: {:ok, event()} | {:error, term()}

  @doc """
  Deletes a calendar event.
  """
  @callback delete_event(
              calendar_id :: String.t(),
              event_id :: String.t(),
              opts :: keyword()
            ) :: :ok | {:error, term()}

  @doc """
  Returns the configured adapter module.
  """
  def adapter do
    Application.get_env(:home_shoots, :calendar_adapter, HomeShoots.Adapters.CalendarMock)
  end

  # Delegate functions to configured adapter
  def get_busy_periods(calendar_id, date_range, opts \\ []) do
    adapter().get_busy_periods(calendar_id, date_range, opts)
  end

  def create_event(calendar_id, event, opts \\ []) do
    adapter().create_event(calendar_id, event, opts)
  end

  def update_event(calendar_id, event_id, event, opts \\ []) do
    adapter().update_event(calendar_id, event_id, event, opts)
  end

  def delete_event(calendar_id, event_id, opts \\ []) do
    adapter().delete_event(calendar_id, event_id, opts)
  end
end
