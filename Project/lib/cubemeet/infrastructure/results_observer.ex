defmodule CubeMeet.Infrastructure.ResultsObserver do
  @moduledoc """
  The supervised backend observer (GoF Observer)
  """

  use GenServer

  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Infrastructure.ResultsCache
  alias CubeMeet.Results.PublicQuery

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  Returns once every event published.
  """
  @spec sync(GenServer.server()) :: :ok
  def sync(server \\ __MODULE__), do: GenServer.call(server, :sync)

  @impl true
  def init(_opts) do
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.observer_topic())
    {:ok, %{}}
  end

  @impl true
  def handle_call(:sync, _from, state), do: {:reply, :ok, state}

  @impl true
  def handle_info({event, payload}, state) do
    best_effort_rebuild(event, payload)
    {:noreply, state}
  end

  def handle_info(_other, state), do: {:noreply, state}

  defp best_effort_rebuild(_event, payload) do
    rebuild(payload)
  rescue
    e ->
      require Logger
      Logger.warning("results observer rebuild skipped: #{Exception.message(e)}")
      :ok
  end

  defp rebuild(%{competition_id: competition_id, round_id: round_id}) do
    if round_id, do: rebuild_round(round_id)
    rebuild_competition(competition_id)
  end

  defp rebuild(%{competition_id: competition_id}) do
    rebuild_competition(competition_id)
  end

  defp rebuild(_payload), do: :ok

  defp rebuild_round(round_id) do
    with {:ok, snapshot} <- PublicQuery.round_snapshot(round_id) do
      ResultsCache.store("results:round:#{round_id}:", snapshot)
      :ok
    end
  end

  defp rebuild_competition(competition_id) do
    with {:ok, snapshot} <- PublicQuery.competition_snapshot(competition_id) do
      ResultsCache.store("results:competition:#{competition_id}:", snapshot)
      :ok
    end
  end
end
