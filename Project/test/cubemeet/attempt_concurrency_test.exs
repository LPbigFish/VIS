defmodule CubeMeet.AttemptConcurrencyTest do
  @moduledoc """
  Durable concurrency and atomicity evidence for attempts (R22/R26, R19):

  * duplicate-attempt race — two workers hold independently checked-out
    normal-pool connections (temp-table distinctness evidence) BEFORE a
    ready/release barrier; the same round-result attempt number may be
    recorded exactly once;
  * a forced audit failure after real early writes proves the whole
    correction (update + audit + recalculation + ranking + version) rolls
    back with no event;
  * positive events are observed together with the committed version read
    from an independent connection.

  Temporary WAL SQLite database, dynamic `CubeMeet.Repo` (pool_size 2,
  IMMEDIATE) — not the shared SQL Sandbox. No sleeps, no production hooks.
  """

  use ExUnit.Case, async: false

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Registrations, Results}
  alias CubeMeet.Competitions.{Competition, Round}
  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}
  alias CubeMeet.Results.{Attempt, AttemptChange, RoundResult}
  alias CubeMeet.Repo

  @migrations Path.join(:code.priv_dir(:cubemeet), "repo/migrations")
  @await 30_000

  setup do
    path =
      Path.join(System.tmp_dir!(), "cubemeet-attempt-#{System.unique_integer([:positive])}.db")

    repo_name = :"attempt_repo_#{System.unique_integer([:positive])}"

    start_supervised!(
      {Repo,
       [
         database: path,
         pool_size: 2,
         pool: DBConnection.ConnectionPool,
         journal_mode: :wal,
         foreign_keys: :on,
         busy_timeout: 5000,
         default_transaction_mode: :immediate,
         name: repo_name
       ]}
    )

    on_exit(fn ->
      Enum.each([path, path <> "-wal", path <> "-shm"], &File.rm/1)
    end)

    Repo.put_dynamic_repo(repo_name)
    Ecto.Migrator.run(Repo, [@migrations], :up, all: true)

    %{repo_name: repo_name, organizer: Fixtures.organizer()}
  end

  # Fully through the public facades: publish → approve → assign → start.
  defp started_round(organizer, recorder, capacity \\ 4) do
    d = Fixtures.discipline()

    attrs =
      Fixtures.valid_competition_attrs()
      |> Map.merge(%{capacity: capacity})
      |> Map.put(:discipline_ids, [d.id])

    {:ok, competition} = Competitions.create_competition(organizer, attrs)
    {:ok, competition} = Competitions.publish_competition(organizer, competition.id)

    round = Repo.one!(from(r in Round, where: r.competition_id == ^competition.id))

    ids =
      CubeMeet.Competitions.CompetitionQuery.offered(competition.id)
      |> Repo.all()
      |> Enum.map(& &1.id)

    user = Fixtures.user()
    {:ok, _} = Registrations.submit_registration(user, competition.id, ids)
    registration = Repo.get_by!(Registration, competition_id: competition.id, user_id: user.id)
    {:ok, _} = Registrations.approve_registration(organizer, registration.id)

    {:ok, _} = Competitions.assign_recorder(organizer, round.id, recorder.id)
    {:ok, _} = Competitions.start_round(organizer, round.id)

    round_result = Repo.one!(from(rr in RoundResult, where: rr.round_id == ^round.id, limit: 1))

    version =
      Repo.one!(from(c in Competition, where: c.id == ^competition.id, select: c.data_version))

    %{
      competition: competition,
      round: round,
      round_result: round_result,
      recorder: recorder,
      organizer: organizer,
      version_after_start: version
    }
  end

  # -- R26: duplicate attempt race on held, distinct connections ----------------

  test "two held checkouts cannot both record the same attempt number", %{
    repo_name: repo_name,
    organizer: organizer
  } do
    recorder = Fixtures.user()
    ctx = started_round(organizer, recorder)
    parent = self()

    workers =
      [{:a, 1}, {:b, 1}]
      |> Enum.map(fn {tag, number} ->
        Task.async(fn ->
          Repo.put_dynamic_repo(repo_name)

          Repo.checkout(fn ->
            Repo.query!("CREATE TEMP TABLE IF NOT EXISTS marker_#{tag} (x)")

            markers =
              Repo.query!("SELECT name FROM temp.sqlite_master WHERE name LIKE 'marker_%'").rows

            send(parent, {:ready, tag, markers})

            receive do
              :release -> :ok
            after
              @await -> raise "worker #{tag} never released"
            end

            Results.record_attempt(ctx.recorder, ctx.round_result.id, %{
              attempt_number: number,
              time_cs: 700,
              status: :ok
            })
          end)
        end)
      end)

    ready =
      for _ <- 1..2 do
        receive do
          {:ready, tag, markers} -> {tag, markers}
        after
          @await -> flunk("workers never became ready")
        end
      end

    assert Enum.sort(ready) == [{:a, [["marker_a"]]}, {:b, [["marker_b"]]}]

    for task <- workers, do: send(task.pid, :release)
    results = Enum.map(workers, &Task.await(&1, @await))

    winners = Enum.count(results, &match?({:ok, %Attempt{}}, &1))
    duplicates = Enum.count(results, &match?({:error, :attempt_exists}, &1))
    busy = Enum.count(results, &match?({:error, :database_busy}, &1))

    assert winners == 1
    assert winners + duplicates + busy == 2

    # Exactly one attempt row, exactly one created-audit entry, and the
    # competition version moved by exactly one (only the winner committed).
    attempts = Repo.all(from(a in Attempt, where: a.round_result_id == ^ctx.round_result.id))
    assert length(attempts) == 1

    assert Repo.aggregate(
             from(c in AttemptChange,
               join: a in Attempt,
               on: a.id == c.attempt_id,
               where: a.round_result_id == ^ctx.round_result.id
             ),
             :count
           ) == 1

    version =
      Repo.one!(
        from(c in Competition, where: c.id == ^ctx.competition.id, select: c.data_version)
      )

    assert version == ctx.version_after_start + 1
  end

  # -- R19/R24: forced failure after early writes rolls back, no event ----------

  test "forced audit failure after early writes rolls back atomically, no event", %{
    organizer: organizer
  } do
    recorder = Fixtures.user()
    ctx = started_round(organizer, recorder)

    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "round:#{ctx.round.id}")
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{ctx.competition.id}")

    assert {:ok, attempt} =
             Results.record_attempt(ctx.recorder, ctx.round_result.id, %{
               attempt_number: 1,
               time_cs: 684,
               status: :ok
             })

    # Drain the inbox of the successful record's events before asserting the
    # failed correction emits none.
    assert_received {:attempt_recorded, _}
    assert_received {:results_updated, _}

    # Isolated, test-scoped constraint on the throwaway DB: this attempt may
    # never gain a SECOND audit entry, so a correction fails AFTER the
    # attempt update (an actual early write) has happened.
    Repo.query!("CREATE UNIQUE INDEX test_one_audit ON attempt_changes (attempt_id)")

    before = Repo.reload!(attempt)
    result_before = Repo.reload!(ctx.round_result)

    version_before =
      Repo.one!(
        from(c in Competition, where: c.id == ^ctx.competition.id, select: c.data_version)
      )

    assert_raise Ecto.ConstraintError, fn ->
      Results.correct_attempt(ctx.recorder, attempt.id, %{time_cs: 900}, "navrch zatížený audit")
    end

    # The attempt row is untouched, no second audit exists, derived values
    # and the competition version are unchanged, and no event was emitted.
    assert Repo.reload!(attempt).time_cs == before.time_cs

    assert Repo.aggregate(from(c in AttemptChange, where: c.attempt_id == ^attempt.id), :count) ==
             1

    result_after = Repo.reload!(ctx.round_result)
    assert result_after.best_time_cs == result_before.best_time_cs
    assert result_after.ranking == result_before.ranking
    assert result_after.calculation_version == result_before.calculation_version

    version_after =
      Repo.one!(
        from(c in Competition, where: c.id == ^ctx.competition.id, select: c.data_version)
      )

    assert version_after == version_before

    refute_received {:attempt_corrected, _}
    refute_received {:results_updated, _}
  end

  # -- R19: positive events observe committed state ------------------------------

  test "attempt_recorded matches the committed version read independently", %{
    repo_name: repo_name,
    organizer: organizer
  } do
    recorder = Fixtures.user()
    ctx = started_round(organizer, recorder)

    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "round:#{ctx.round.id}")
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{ctx.competition.id}")

    assert {:ok, _attempt} =
             Results.record_attempt(ctx.recorder, ctx.round_result.id, %{
               attempt_number: 1,
               time_cs: 684,
               status: :ok
             })

    assert_received {:attempt_recorded, %{attempt_id: _, data_version: version}}
    assert_received {:results_updated, %{data_version: ^version}}

    committed =
      Task.async(fn ->
        Repo.put_dynamic_repo(repo_name)

        Repo.one!(
          from(c in Competition, where: c.id == ^ctx.competition.id, select: c.data_version)
        )
      end)
      |> Task.await(@await)

    assert committed == version
  end
end
