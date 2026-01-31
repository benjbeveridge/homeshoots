defmodule HomeShoots.Adapters.CalendarMock do
  @moduledoc """
  Mock implementation of CalendarAdapter for testing.

  Can be configured with predefined busy periods or use defaults.
  In tests, use Mox to define expectations instead.
  """

  @behaviour HomeShoots.Adapters.CalendarAdapter

  @impl true
  def get_busy_periods(_calendar_id, _date_range, opts \\ []) do
    busy_periods = Keyword.get(opts, :mock_busy_periods, default_busy_periods())
    {:ok, busy_periods}
  end

  @impl true
  def create_event(_calendar_id, event, _opts \\ []) do
    created_event = %{
      id: "mock_event_#{:erlang.unique_integer([:positive])}",
      summary: event[:summary] || event["summary"],
      start_time: event[:start_time] || event["start_time"],
      end_time: event[:end_time] || event["end_time"],
      location: event[:location] || event["location"],
      description: event[:description] || event["description"]
    }

    {:ok, created_event}
  end

  @impl true
  def update_event(_calendar_id, event_id, event, _opts \\ []) do
    updated_event = %{
      id: event_id,
      summary: event[:summary] || event["summary"],
      start_time: event[:start_time] || event["start_time"],
      end_time: event[:end_time] || event["end_time"],
      location: event[:location] || event["location"],
      description: event[:description] || event["description"]
    }

    {:ok, updated_event}
  end

  @impl true
  def delete_event(_calendar_id, _event_id, _opts \\ []) do
    :ok
  end

  defp default_busy_periods do
    # Return empty by default - tests should set specific busy periods
    []
  end
end
