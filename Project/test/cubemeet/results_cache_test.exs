defmodule CubeMeet.ResultsCacheTest do
  @moduledoc """
  Isolated Cache-Aside behaviour (R20/R27): miss/hit, invalidation/refill,
  old-version snapshots never served, restart and outage fallback to SQLite,
  and the configured size bound. Every test runs against its own supervised
  Cachex instance via the `:results_cache_name` override — the shared app
  cache and the working databases are untouched.
  """

  use ExUnit.Case, async: false

  alias CubeMeet.Infrastructure.ResultsCache

  setup do
    name = :"cache_#{System.unique_integer([:positive])}"
    Application.put_env(:cubemeet, :results_cache_name, name)
    start_supervised!(%{id: name, start: {Cachex, :start_link, [name, []]}})

    on_exit(fn -> Application.delete_env(:cubemeet, :results_cache_name) end)

    %{cache: name}
  end

  defp bump_loader do
    count = Process.get(:loader_calls, 0)
    Process.put(:loader_calls, count + 1)
    count + 1
  end

  defp loader_count, do: Process.get(:loader_calls, 0)

  test "miss loads once and stores under its version key; hit never reloads", %{cache: cache} do
    Process.put(:loader_calls, 0)
    prefix = "results:competition:77:"

    {:ok, snapshot} =
      ResultsCache.fetch(prefix, fn -> 1 end, fn ->
        bump_loader()
        {:ok, %{version: 1, data: %{leaderboard: :v1}}}
      end)

    assert snapshot.version == 1
    assert loader_count() == 1

    {:ok, snapshot} =
      ResultsCache.fetch(prefix, fn -> 1 end, fn ->
        bump_loader()
        {:ok, %{version: 1, data: %{leaderboard: :v1}}}
      end)

    assert snapshot.version == 1
    assert loader_count() == 1

    assert {:ok, %{version: 1, data: %{leaderboard: :v1}}} =
             Cachex.get(cache, "results:competition:77:v1")
  end

  test "a version change is a miss: refill under the new version, old key never served", %{
    cache: cache
  } do
    Process.put(:loader_calls, 0)
    prefix = "results:competition:78:"
    version = fn -> Process.get(:v, 1) end

    {:ok, _} =
      ResultsCache.fetch(prefix, version, fn ->
        bump_loader()
        {:ok, %{version: version.(), data: %{at: version.()}}}
      end)

    assert loader_count() == 1

    Process.put(:v, 2)

    {:ok, snapshot} =
      ResultsCache.fetch(prefix, version, fn ->
        bump_loader()
        {:ok, %{version: version.(), data: %{at: version.()}}}
      end)

    assert snapshot.version == 2
    assert loader_count() == 2
    assert {:ok, %{version: 1}} = Cachex.get(cache, prefix <> "v1")
    assert {:ok, %{version: 2}} = Cachex.get(cache, prefix <> "v2")
  end

  test "a commit between the scalar read and the loader stores ONLY under the snapshot's own version, then current reads hit",
       %{
         cache: cache
       } do
    Process.put(:loader_calls, 0)
    prefix = "results:competition:83:"
    # Deterministic interleave of a concurrent commit: the scalar read
    # returns v1, the commit lands, then the one-consistent-tx loader
    # returns the v2 snapshot (scalar bumped inside the loader).
    scalar = fn -> Process.get(:v, 1) end

    {:ok, snapshot} =
      ResultsCache.fetch(prefix, scalar, fn ->
        bump_loader()
        Process.put(:v, 2)
        {:ok, %{version: 2, data: %{at: 2}}}
      end)

    assert snapshot.version == 2
    assert loader_count() == 1
    assert {:ok, %{version: 2}} = Cachex.get(cache, prefix <> "v2")
    assert {:ok, nil} = Cachex.get(cache, prefix <> "v1")

    # The next read at the CURRENT version is a hit without any loader call.
    {:ok, snapshot} =
      ResultsCache.fetch(prefix, scalar, fn ->
        bump_loader()
        {:ok, %{version: 2, data: %{at: 2}}}
      end)

    assert snapshot.version == 2
    assert loader_count() == 1
  end

  test "a stale stored snapshot is never served as current" do
    prefix = "results:competition:79:"
    ResultsCache.store(prefix, %{version: 1, data: %{old: true}})

    {:ok, snapshot} =
      ResultsCache.fetch(prefix, fn -> 2 end, fn -> {:ok, %{version: 2, data: %{old: false}}} end)

    assert snapshot.version == 2
    refute snapshot.data.old
  end

  test "invalidation forces the next read to reload (refill)" do
    Process.put(:loader_calls, 0)
    prefix = "results:competition:80:"

    {:ok, _} =
      ResultsCache.fetch(prefix, fn -> 1 end, fn ->
        bump_loader()
        {:ok, %{version: 1, data: %{}}}
      end)

    assert loader_count() == 1
    :ok = ResultsCache.invalidate_competition(80)

    {:ok, _} =
      ResultsCache.fetch(prefix, fn -> 1 end, fn ->
        bump_loader()
        {:ok, %{version: 1, data: %{}}}
      end)

    assert loader_count() == 2
  end

  test "cache restart: outage falls back to the loader, refill after restart", %{cache: cache} do
    Process.put(:loader_calls, 0)
    prefix = "results:competition:81:"

    loader = fn ->
      bump_loader()
      {:ok, %{version: 1, data: %{}}}
    end

    {:ok, _} = ResultsCache.fetch(prefix, fn -> 1 end, loader)
    assert loader_count() == 1

    stop_supervised!(cache)

    {:ok, _} = ResultsCache.fetch(prefix, fn -> 1 end, loader)
    assert loader_count() == 2

    {:ok, _} = Cachex.start_link(cache, [])
    {:ok, _} = ResultsCache.fetch(prefix, fn -> 1 end, loader)
    assert loader_count() == 3
  end

  test "cache outage (unknown instance) falls back to SQLite reads without error" do
    Application.put_env(:cubemeet, :results_cache_name, :"not_started_#{System.unique_integer()}")

    {:ok, snapshot} =
      ResultsCache.fetch("results:competition:82:", fn -> 5 end, fn ->
        {:ok, %{version: 5, data: %{db: true}}}
      end)

    assert snapshot.version == 5
    assert snapshot.data.db
  after
    Application.delete_env(:cubemeet, :results_cache_name)
  end

  test "configured size bound is enforced after writes" do
    Application.put_env(:cubemeet, :results_cache, max_entries: 3)
    Application.put_env(:cubemeet, :results_cache_name, :"bounded_#{System.unique_integer()}")
    cache = Application.get_env(:cubemeet, :results_cache_name)
    start_supervised!(%{id: cache, start: {Cachex, :start_link, [cache, []]}})

    for id <- 1..6 do
      :ok = ResultsCache.store("results:competition:#{id}:", %{version: 1, data: %{}})
    end

    {:ok, size} = Cachex.size(cache)
    assert size <= 3
  after
    Application.delete_env(:cubemeet, :results_cache)
    Application.delete_env(:cubemeet, :results_cache_name)
  end
end
