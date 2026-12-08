defmodule CubeMeet.Infrastructure.Events do
  alias CubeMeet.PubSub

  @doc "Best-effort broadcast of `{event, payload}` on `topic`; never raises."
  @spec broadcast(String.t(), atom(), map()) :: :ok
  def broadcast(topic, event, payload) do
    Phoenix.PubSub.broadcast(PubSub, topic, {event, payload})
  rescue
    _ -> :ok
  end

  @doc "Topic for everything concerning one competition."
  @spec competition_topic(pos_integer()) :: String.t()
  def competition_topic(competition_id), do: "competition:#{competition_id}"

  @doc "Topic for one round's live events (attempts, leaderboard refresh)."
  @spec round_topic(pos_integer()) :: String.t()
  def round_topic(round_id), do: "round:#{round_id}"

  @spec observer_topic() :: String.t()
  def observer_topic, do: "results_observer"

  @doc "Best-effort observer fan-out; never fails the caller."
  @spec broadcast_observer(atom(), map()) :: :ok
  def broadcast_observer(event, payload), do: broadcast(observer_topic(), event, payload)

  @doc "Topic for one user's personal events (own registrations/results)."
  @spec user_topic(pos_integer()) :: String.t()
  def user_topic(user_id), do: "user:#{user_id}"
end
