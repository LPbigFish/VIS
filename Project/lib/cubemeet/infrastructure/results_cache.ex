defmodule CubeMeet.Infrastructure.ResultsCache do
  require Logger

  @spec fetch(String.t(), (-> integer()), (-> {:ok, %{version: integer(), data: term()}})) ::
          {:ok, %{version: integer(), data: term()}} | {:error, term()}
  def fetch(key_prefix, load_version, load_snapshot) do
    version = load_version.()
    key = key_prefix <> "v#{version}"

    case safe_get(key) do
      {:ok, %{} = snapshot} ->
        {:ok, snapshot}

      _ ->
        case load_snapshot.() do
          {:ok, %{} = snapshot} ->
            store(key_prefix, snapshot)
            {:ok, snapshot}

          error ->
            error
        end
    end
  end

  @doc """
  Stores a freshly built snapshot under its own version key (used by the
  observer's rebuilds). Best-effort: failures are logged and swallowed.
  """
  @spec store(String.t(), %{version: integer(), data: term()}) :: :ok
  def store(key_prefix, %{version: version} = snapshot) do
    safe_put(key_prefix <> "v#{version}", snapshot)
  end

  @doc "Removes every cached entry of one competition (all versions)."
  @spec invalidate_competition(pos_integer()) :: :ok
  def invalidate_competition(competition_id) do
    invalidate_prefix("results:competition:#{competition_id}:")
  end

  @doc "Removes every cached entry of one round (all versions)."
  @spec invalidate_round(round_id) :: :ok when round_id: pos_integer()
  def invalidate_round(round_id) do
    invalidate_prefix("results:round:#{round_id}:")
  end

  @doc "Best-effort prefix invalidation; a cache outage never raises."
  @spec invalidate_prefix(String.t()) :: :ok
  def invalidate_prefix(prefix) do
    case Cachex.keys(cache()) do
      {:ok, keys} ->
        Enum.each(keys, fn key ->
          if String.starts_with?(key, prefix), do: Cachex.del(cache(), key)
        end)

      {:error, _} ->
        :ok
    end

    :ok
  rescue
    _ -> :ok
  end

  defp cache, do: Application.get_env(:cubemeet, :results_cache_name, :results_cache)

  defp ttl_ms do
    :cubemeet
    |> Application.get_env(:results_cache, [])
    |> Keyword.get(:ttl_ms, :timer.seconds(60))
  end

  defp max_entries do
    :cubemeet
    |> Application.get_env(:results_cache, [])
    |> Keyword.get(:max_entries, 1000)
  end

  defp safe_get(key) do
    Cachex.get(cache(), key)
  rescue
    _ -> {:error, :cache_unavailable}
  end

  defp safe_put(key, snapshot) do
    cache = cache()
    Cachex.put(cache, key, snapshot, ttl: ttl_ms())
    Cachex.prune(cache, max_entries())
    :ok
  rescue
    e ->
      Logger.warning("results cache write failed (falling back to DB): #{Exception.message(e)}")
      :ok
  end
end
