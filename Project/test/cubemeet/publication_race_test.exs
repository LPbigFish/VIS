defmodule CubeMeet.PublicationRaceTest do
  @moduledoc """
  Real SQLite concurrency evidence for UC05 finalization (R20/R22/R25):

  * record-vs-confirm on two held independent normal-pool connections
    (temp-table distinctness) with a ready/release barrier — the only legal
    serialized outcomes are a successful confirmation and a guard-failed
    record (`:round_not_active`) or an explicit `:database_busy`;
  * snapshot-loader consistency under a controlled interleave on real
    independent connections: a deferred read transaction holds one consistent
    version+data snapshot while a concurrent writer commits;
  * a post-early-write failure (test-scoped unique index on the throwaway
    DB) rolls back the whole finalization — no version bump, no close, no
    events.

  Temporary WAL SQLite database, dynamic `CubeMeet.Repo` (pool_size 3,
  IMMEDIATE) — not the shared sandbox. No sleeps, no production fault hooks.
  """

  use ExUnit.Case, async: false

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Results, ResultsFlow}
  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Results.{Attempt, AttemptChange, PublicQuery, RoundResult}
  alias CubeMeet.Repo

  @migrations Path.join(:code.priv_dir(:cubemeet), "repo/migrations")
  @await 30_000

  setup do
    path =
      Path.join(System.tmp_dir!(), "cubemeet-pubrace-#{System.unique_integer([:positive])}.db")

    repo_name = :"pubrace_repo_#{System.unique_integer([:positive])}"

    start_supervised!(
      {Repo,
       [
         database: path,
         pool_size: 3,
         pool: DBConnection.ConnectionPool,
         journal_mode: :wal,
         foreign_keys: :on,
         busy_timeout: 5000,
         default_transaction_mode: :immediate,
         name: repo_name
       ]}
    )

    on_exit(fn ->
      Repo.put_dynamic_repo(CubeMeet.Repo)
      Enum.each([path, path <> "-wal", path <> "-shm"], &File.rm/1)
    end)

    Repo.put_dynamic_repo(repo_name)
    Ecto.Migrator.run(Repo, [@migrations], :up, all: true)

    %{repo_name: repo_name}
  end

  defp publishable_ctx do
    base = ResultsFlow.published_competition()
    competitor = Fixtures.user()
    ctx = ResultsFlow.start_with_participants(base, [%{user: competitor}])
    round_result = ResultsFlow.round_result_for_user(ctx.round.id, competitor.id)

    :ok = ResultsFlow.record_all(ctx.organizer, round_result, [700, 684, 690, 710, 680])
    {:ok, _} = Competitions.close_round(ctx.organizer, ctx.round.id)

    Map.merge(ctx, %{round_result: round_result})
  end

  defp version(competition_id) do
    Repo.one!(from(c in Competition, where: c.id == ^competition_id, select: c.data_version))
  end

  defp held_worker(repo_name, tag, parent, op) do
    Task.async(fn ->
      Repo.put_dynamic_repo(repo_name)

      Repo.checkout(fn ->
        Repo.query!("CREATE TEMP TABLE IF NOT EXISTS marker_#{tag} (x)")

        assert Repo.query!("SELECT name FROM temp.sqlite_master WHERE name LIKE 'marker_%'").rows ==
                 [["marker_#{tag}"]]

        send(parent, {:ready, tag})

        receive do
          :release -> :ok
        after
          @await -> raise "worker #{tag} never released"
        end

        op.()
      end)
    end)
  end

  # -- record/correction vs confirmation race (R22/R26 pattern) -----------------

  test "record vs confirm on held connections: legal serialized outcome, invariants intact", %{
    repo_name: repo_name
  } do
    ctx = publishable_ctx()
    v_before = version(ctx.competition.id)
    parent = self()

    record_task =
      held_worker(repo_name, :record, parent, fn ->
        Results.record_attempt(ctx.organizer, ctx.round_result.id, %{
          attempt_number: 5,
          time_cs: 900,
          status: :ok
        })
      end)

    confirm_task =
      held_worker(repo_name, :confirm, parent, fn ->
        Results.confirm_publication(ctx.organizer, ctx.competition.id, v_before)
      end)

    for _ <- 1..2 do
      receive do
        {:ready, _tag} -> :ok
      after
        @await -> flunk("workers never became ready")
      end
    end

    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{ctx.competition.id}")
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "round:#{ctx.round.id}")
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.observer_topic())

    for task <- [record_task, confirm_task], do: send(task.pid, :release)

    record_result = Task.await(record_task, @await)
    confirm_result = Task.await(confirm_task, @await)

    assert match?({:ok, %Competition{}}, confirm_result)
    assert record_result in [{:error, :round_not_active}, {:error, :database_busy}]

    # Invariants: exactly the seeded attempts/audits, no partial record write,
    # one closed+published competition, version moved exactly once.
    assert Repo.aggregate(
             from(a in Attempt, where: a.round_result_id == ^ctx.round_result.id),
             :count
           ) == 5

    assert Repo.aggregate(
             from(c in AttemptChange,
               join: a in Attempt,
               on: a.id == c.attempt_id,
               where: a.round_result_id == ^ctx.round_result.id
             ),
             :count
           ) == 5

    competition = Repo.reload!(ctx.competition)
    assert competition.status == :closed
    assert competition.results_published_at != nil
    assert competition.data_version == v_before + 1
    assert Repo.reload!(ctx.round_result).ranking == 1

    # Exactly one publication event with the committed version, no attempt event.
    v_after = v_before + 1
    assert_received {:competition_closed, %{data_version: ^v_after}}
    assert_received {:competition_closed, %{data_version: ^v_after}}
    refute_received {:attempt_recorded, _}
  end

  # -- consistent snapshot loaders under real interleave (R20) ------------------

  test "snapshot loader holds one consistent version+data snapshot across a concurrent commit", %{
    repo_name: repo_name
  } do
    base = ResultsFlow.published_competition()
    competitor = Fixtures.user()
    ctx = ResultsFlow.start_with_participants(base, [%{user: competitor}])
    round_result = ResultsFlow.round_result_for_user(ctx.round.id, competitor.id)

    {:ok, _} =
      Results.record_attempt(ctx.organizer, round_result.id, %{
        attempt_number: 1,
        time_cs: 684,
        status: :ok
      })

    v1 = version(ctx.competition.id)
    parent = self()

    reader =
      Task.async(fn ->
        Repo.put_dynamic_repo(repo_name)

        Repo.transaction(
          fn ->
            {:ok, snap1} = PublicQuery.round_snapshot(ctx.round.id)
            send(parent, {:reader_ready, snap1})

            receive do
              :release -> :ok
            after
              @await -> raise "reader never released"
            end

            {:ok, snap2} = PublicQuery.round_snapshot(ctx.round.id)
            {snap1, snap2}
          end,
          mode: :deferred
        )
      end)

    receive do
      {:reader_ready, snap} ->
        assert snap.version == v1
        assert [%{best_time_cs: 684}] = snap.data.entries
    after
      @await -> flunk("reader never became ready")
    end

    # A concurrent writer commits while the reader's transaction is open
    # (WAL: a deferred read transaction does not block the writer).
    assert {:ok, _} =
             Results.record_attempt(ctx.organizer, round_result.id, %{
               attempt_number: 2,
               time_cs: 700,
               status: :ok
             })

    v2 = version(ctx.competition.id)
    assert v2 == v1 + 1

    send(reader.pid, :release)
    assert {:ok, {snap1, snap2}} = Task.await(reader, @await)

    # Both in-tx reads saw the SAME old consistent snapshot: version and
    # data never torn, the new version was never observed mid-flight.
    assert snap1.version == v1
    assert snap2.version == v1
    assert snap1.data == snap2.data

    # A fresh read observes the committed current state.
    assert {:ok, fresh} = PublicQuery.round_snapshot(ctx.round.id)
    assert fresh.version == v2
    assert [%{best_time_cs: 684}] = fresh.data.entries
  end

  # -- finalization atomicity: failure AFTER early ranking writes ---------------

  test "post-early-write failure rolls back the whole finalization" do
    ctx = publishable_ctx()
    v_before = version(ctx.competition.id)

    calc_before =
      Repo.one!(
        from(rr in RoundResult,
          where: rr.id == ^ctx.round_result.id,
          select: rr.calculation_version
        )
      )

    # Test-scoped constraint on the throwaway DB: this organizer may never
    # have a SECOND closed competition, so the close update — which runs
    # AFTER the ranking writes inside the transaction — fails.
    Fixtures.competition(ctx.organizer, status: :closed)

    Repo.query!(
      "CREATE UNIQUE INDEX test_one_closed ON competitions (organizer_id) WHERE status = 'closed'"
    )

    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{ctx.competition.id}")
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.observer_topic())

    assert_raise Ecto.ConstraintError, fn ->
      Results.confirm_publication(ctx.organizer, ctx.competition.id, v_before)
    end

    # Nothing persisted: no close, no publish time, no version bump, no
    # derived-field/ranking write survived, no event was broadcast.
    competition = Repo.reload!(ctx.competition)
    assert competition.status != :closed
    assert competition.results_published_at == nil
    assert competition.data_version == v_before
    assert Repo.reload!(ctx.round_result).calculation_version == calc_before
    refute_received {:competition_closed, _}
  end
end
