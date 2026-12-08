defmodule CubeMeet.ResultsObserverTest do
  @moduledoc """
  Real supervised observer behaviour (R18/R19/R21/R27): an event after
  commit triggers a rebuild of the affected round/competition read models
  from the CURRENT database snapshot; a delayed/old event only refreshes
  (never relabels old data as current); rebuilds carry no private data and
  the observer survives bogus payloads (best-effort).

  The observer is started only AFTER seeding so its rebuilds never contend
  with the seeding writes; it shares the test's sandboxed connection via
  `Sandbox.allow/3`.
  """

  use CubeMeet.DataCase, async: false

  import Ecto.Query

  alias CubeMeet.Competitions
  alias CubeMeet.Competitions.CompetitionQuery
  alias CubeMeet.Fixtures
  alias CubeMeet.Infrastructure.{Events, ResultsCache, ResultsObserver}
  alias CubeMeet.Registrations
  alias CubeMeet.Registrations.Registration
  alias CubeMeet.Competitions.Round
  alias CubeMeet.Repo
  alias CubeMeet.Results
  alias CubeMeet.Results.RoundResult

  setup do
    name = :"cache_#{System.unique_integer([:positive])}"
    Application.put_env(:cubemeet, :results_cache_name, name)
    start_supervised!({Cachex, name: name})

    on_exit(fn -> Application.delete_env(:cubemeet, :results_cache_name) end)

    %{cache: name}
  end

  # Observer is started per-test AFTER seeding; sandbox sharing is granted
  # so the observer can read this test's data.
  defp start_observer do
    observer = :"observer_#{System.unique_integer([:positive])}"
    start_supervised!(%{id: observer, start: {ResultsObserver, :start_link, [[name: observer]]}})
    Ecto.Adapters.SQL.Sandbox.allow(CubeMeet.Repo, self(), Process.whereis(observer))
    observer
  end

  # Full public-facade flow: publish → approve → self-assign recorder → start.
  defp started_round do
    organizer = Fixtures.organizer()
    d = Fixtures.discipline()

    attrs =
      Fixtures.valid_competition_attrs()
      |> Map.put(:discipline_ids, [d.id])

    {:ok, competition} = Competitions.create_competition(organizer, attrs)
    {:ok, competition} = Competitions.publish_competition(organizer, competition.id)

    round =
      Repo.one!(
        from(r in "rounds", where: r.competition_id == ^competition.id, select: %{id: r.id})
      )

    ids = CompetitionQuery.offered(competition.id) |> Repo.all() |> Enum.map(& &1.id)

    competitor = Fixtures.user()
    {:ok, _} = Registrations.submit_registration(competitor, competition.id, ids)

    registration =
      Repo.one!(
        from(reg in Registration,
          where: reg.competition_id == ^competition.id and reg.user_id == ^competitor.id,
          select: reg
        )
      )

    {:ok, _} = Registrations.approve_registration(organizer, registration.id)
    {:ok, _} = Competitions.assign_recorder(organizer, round.id, organizer.id)
    {:ok, _} = Competitions.start_round(organizer, round.id)

    round_result = Repo.one!(from(rr in RoundResult, where: rr.round_id == ^round.id, limit: 1))

    %{
      organizer: organizer,
      competition: competition,
      round: round,
      round_result: round_result,
      competitor: competitor,
      offered_ids: ids
    }
  end

  defp cached_round(cache, round_id) do
    version =
      Repo.one!(
        from(c in "competitions",
          join: r in "rounds",
          on: r.competition_id == c.id,
          where: r.id == ^round_id,
          select: c.data_version
        )
      )

    Cachex.get(cache, "results:round:#{round_id}:v#{version}")
  end

  test "a post-commit event rebuilds the affected read models into the cache", %{cache: cache} do
    ctx = started_round()

    assert {:ok, _} =
             Results.record_attempt(ctx.organizer, ctx.round_result.id, %{
               attempt_number: 1,
               time_cs: 684,
               status: :ok
             })

    observer = start_observer()

    assert {:ok, _} =
             Results.record_attempt(ctx.organizer, ctx.round_result.id, %{
               attempt_number: 2,
               time_cs: 700,
               status: :ok
             })

    :ok = ResultsObserver.sync(Process.whereis(observer))

    assert {:ok, snapshot} = cached_round(cache, ctx.round.id)
    assert snapshot.version == Repo.reload!(ctx.competition).data_version
    assert snapshot.data.final == false

    assert [%{best_time_cs: 684, user_name: name, result_status: :in_progress}] =
             snapshot.data.entries

    assert is_binary(name)
    refute Map.has_key?(hd(snapshot.data.entries), :email)
    assert Process.alive?(Process.whereis(observer))
  end

  test "a delayed OLD event only refreshes to the CURRENT version", %{cache: cache} do
    ctx = started_round()
    observer = start_observer()

    {:ok, _} =
      Results.record_attempt(ctx.organizer, ctx.round_result.id, %{
        attempt_number: 1,
        time_cs: 684,
        status: :ok
      })

    version_before = Repo.reload!(ctx.competition).data_version

    {:ok, _} =
      Results.record_attempt(ctx.organizer, ctx.round_result.id, %{
        attempt_number: 2,
        time_cs: 700,
        status: :ok
      })

    version_after = Repo.reload!(ctx.competition).data_version
    assert version_after == version_before + 1

    :ok = ResultsObserver.sync(Process.whereis(observer))

    # Simulate a delayed old event (stale payload from the first write): the
    # rebuild must read the CURRENT snapshot, never relabel old data.
    Events.broadcast_observer(:attempt_recorded, %{
      competition_id: ctx.competition.id,
      round_id: ctx.round.id,
      data_version: version_before
    })

    :ok = ResultsObserver.sync(Process.whereis(observer))

    assert {:ok, snapshot} = cached_round(cache, ctx.round.id)
    assert snapshot.version == version_after
    assert length(snapshot.data.entries) == 1
  end

  test "bogus payloads never crash the supervised observer" do
    observer = start_observer()

    Events.broadcast_observer(:attempt_recorded, %{competition_id: 987_654, round_id: 987_654})
    Events.broadcast_observer(:results_updated, %{})
    :ok = ResultsObserver.sync(Process.whereis(observer))

    assert Process.alive?(Process.whereis(observer))
    assert ResultsCache.invalidate_competition(987_654) == :ok
    assert is_atom(ResultsCache.invalidate_round(987_654))
  end
end
