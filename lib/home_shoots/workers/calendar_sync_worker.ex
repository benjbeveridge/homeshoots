defmodule HomeShoots.Workers.CalendarSyncWorker do
  @moduledoc """
  Oban worker for syncing photographer Google Calendars.
  Runs periodically to update availability cache.
  """
  use Oban.Worker, queue: :calendar_sync, max_attempts: 3

  require Logger

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    case args do
      %{"photographer_id" => photographer_id} ->
        sync_photographer(photographer_id)

      _ ->
        sync_all_photographers()
    end
  end

  defp sync_photographer(photographer_id) do
    Logger.info("Syncing calendar for photographer #{photographer_id}")
    # TODO: Implement calendar sync
    :ok
  end

  defp sync_all_photographers do
    Logger.info("Syncing all photographer calendars")
    # TODO: Implement bulk calendar sync
    :ok
  end
end
