defmodule CubeMeet.PublicationTest do
  @moduledoc """
  UC05 prepare_publication/2 and confirm_publication/3 through the `Results`
  facade (R12/R22/R24/R25, AM2/AM3): owner-only, consistent no-write preview
  recomputed from ATTEMPTS, optimistic version check, serialized all-or-nothing
  finalization (recompute + persist derived fields/rankings, close, publish
  timestamp, atomic version), post-commit cache invalidation and events,
  stale/incomplete/authorization guards, and final-close write guards.
  """

  use ExUnit.Case, async: false

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Results, ResultsFlow}
  alias CubeMeet.Competitions.{Competition, CompetitionDiscipline, Round}
  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Results.{Attempt, RoundResult}
  alias CubeMeet.Repo

  @migrations Path.join(:code.priv_dir(:cubemeet), "repo/migrations")

  setup do
    # Throwaway WAL SQLite DB per test with a dynamic Repo (the proven
    # attempt_concurrency pattern): the app observer's best-effort rebuilds
    # then read the same DB without sandbox/ownership read-write conflicts,
    # and no test state leaks into the shared working databases.
    path =
      Path.join(System.tmp_dir!(), "cubemeet-pub-#{System.unique_integer([:positive])}.db")

    repo_name = :"pub_repo_#{System.unique_integer([:positive])}"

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

    name = :"cache_#{System.unique_integer([:positive])}"
    Application.put_env(:cubemeet, :results_cache_name, name)
    start_supervised!({Cachex, name: name})
    on_exit(fn -> Application.delete_env(:cubemeet, :results_cache_name) end)

    %{cache: name}
  end

  # NOTE: `put_dynamic_repo` is process-local, so a background observer
  # GenServer cannot share the throwaway repo; observer rebuild behaviour is
  # covered by results_observer_test.exs (kernel, verifier-cache-2). This
  # file asserts post-commit invalidation, events and facade coherence.
  defp publishable_ctx do
    base = ResultsFlow.published_competition()
    competitor = Fixtures.user()
    ctx = ResultsFlow.start_with_participants(base, [%{user: competitor}])
    round_result = ResultsFlow.round_result_for_user(ctx.round.id, competitor.id)

    :ok = ResultsFlow.record_all(ctx.organizer, round_result, [700, 684, 690, 710, 680])
    {:ok, _} = Competitions.close_round(ctx.organizer, ctx.round.id)

    Map.merge(ctx, %{competitor: competitor, round_result: round_result})
  end

  defp competition_version(competition_id) do
    Repo.one!(from(c in Competition, where: c.id == ^competition_id, select: c.data_version))
  end

  defp corrupt_derived(round_result_id) do
    # Test-only corruption of persisted derived fields: the preview/confirm
    # must recompute from ATTEMPTS, never present these values.
    Repo.update_all(from(rr in RoundResult, where: rr.id == ^round_result_id),
      set: [best_time_cs: 999_999, average_time_cs: 999_999]
    )
  end

  test "prepare: flat recomputed preview + readiness, never writes" do
    ctx = publishable_ctx()
    corrupt_derived(ctx.round_result.id)

    assert {:ok, preview} = Results.prepare_publication(ctx.organizer, ctx.competition.id)
    assert is_map(preview) and not is_struct(preview)
    assert preview.competition_id == ctx.competition.id
    assert preview.data_version == competition_version(ctx.competition.id)
    assert preview.ready_to_publish == true
    assert preview.missing_attempts == []
    assert preview.missing_results == []
    assert preview.unclosed_rounds == []

    assert [%{round_id: _, format: :average_of_five, status: :closed, entries: [entry]}] =
             preview.results

    # Recomputed from attempts — not the corrupted persisted fields.
    assert entry.best_time_cs == 680
    assert entry.average_time_cs == 691
    assert entry.ranking == 1
    assert entry.result_status == :complete

    # Read-only: DB still carries the corrupted fields, version untouched.
    stored = Repo.reload!(ctx.round_result)
    assert stored.best_time_cs == 999_999

    assert Repo.aggregate(
             from(a in Attempt, where: a.round_result_id == ^ctx.round_result.id),
             :count
           ) == 5

    assert competition_version(ctx.competition.id) == preview.data_version
  end

  test "prepare authorization and state errors" do
    ctx = publishable_ctx()

    assert Results.prepare_publication(Fixtures.user(), ctx.competition.id) ==
             {:error, :forbidden}

    assert Results.prepare_publication(9_999_999, ctx.competition.id) == {:error, :not_found}

    assert Results.prepare_publication(:forged_actor, ctx.competition.id) ==
             {:error, :invalid_actor}

    assert Results.prepare_publication(ctx.organizer, 9_999_999) == {:error, :not_found}

    discipline = Fixtures.discipline()
    attrs = Fixtures.valid_competition_attrs() |> Map.put(:discipline_ids, [discipline.id])
    {:ok, draft} = Competitions.create_competition(ctx.organizer, attrs)
    assert Results.prepare_publication(ctx.organizer, draft.id) == {:error, :competition_not_open}

    {:ok, _} =
      Results.confirm_publication(
        ctx.organizer,
        ctx.competition.id,
        competition_version(ctx.competition.id)
      )

    assert Results.prepare_publication(ctx.organizer, ctx.competition.id) ==
             {:error, :competition_closed}
  end

  test "confirm: recompute+persist, close, fresh return, events, cache invalidation", %{
    cache: cache
  } do
    ctx = publishable_ctx()
    corrupt_derived(ctx.round_result.id)

    round_prefix = "results:round:#{ctx.round.id}:"
    assert {:ok, provisional} = Results.round_leaderboard(ctx.round.id)
    stale_key = round_prefix <> "v#{provisional.version}"

    Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.competition_topic(ctx.competition.id))
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.observer_topic())

    assert {:ok, preview} = Results.prepare_publication(ctx.organizer, ctx.competition.id)
    v = preview.data_version

    calc_before =
      Repo.one!(
        from(rr in RoundResult,
          where: rr.id == ^ctx.round_result.id,
          select: rr.calculation_version
        )
      )

    assert {:ok, closed} = Results.confirm_publication(ctx.organizer, ctx.competition.id, v)

    # Fresh committed return, not a stale struct.
    assert closed.status == :closed
    assert closed.results_published_at != nil
    assert closed.data_version == v + 1
    assert Repo.reload!(ctx.competition).data_version == v + 1

    # Recomputed + persisted derived fields and final ranking.
    finalized = Repo.reload!(ctx.round_result)
    assert finalized.best_time_cs == 680
    assert finalized.average_time_cs == 691
    assert finalized.ranking == 1
    assert finalized.calculation_version == calc_before + 1

    # Post-commit events on both topics.
    assert_received {:competition_closed, %{competition_id: id, data_version: dv}}
    assert id == ctx.competition.id and dv == v + 1
    assert_received {:competition_closed, %{data_version: dv2}}
    assert dv2 == v + 1

    # The pre-confirm provisional key is gone (invalidation); the round read
    # refills FINAL data at the new version, and the facade is coherent.
    assert {:ok, nil} = Cachex.get(cache, stale_key)

    assert {:ok, final_round} = Results.round_leaderboard(ctx.round.id)
    assert final_round.version == v + 1
    assert final_round.data.final == true
    assert [%{ranking: 1}] = final_round.data.entries

    assert {:ok, final_aggregate} = Results.competition_results(ctx.competition.id)
    assert final_aggregate.version == v + 1
    assert final_aggregate.data.final == true
  end

  test "stale version after a post-preview mutation leaves everything unchanged" do
    ctx = publishable_ctx()

    assert {:ok, preview} = Results.prepare_publication(ctx.organizer, ctx.competition.id)

    # A real snapshot-affecting mutation after the preview: reopen + re-close.
    {:ok, _} = Competitions.reopen_round(ctx.organizer, ctx.round.id)
    {:ok, _} = Competitions.close_round(ctx.organizer, ctx.round.id)

    assert Results.confirm_publication(ctx.organizer, ctx.competition.id, preview.data_version) ==
             {:error, :stale_version}

    competition = Repo.reload!(ctx.competition)
    assert competition.status != :closed
    assert competition.results_published_at == nil
    assert competition.data_version == competition_version(ctx.competition.id)

    # Re-confirming with the CURRENT version succeeds.
    assert {:ok, _} =
             Results.confirm_publication(
               ctx.organizer,
               ctx.competition.id,
               competition_version(ctx.competition.id)
             )
  end

  test "incomplete competition: unclosed round, missing attempt, missing ENTIRE result" do
    # Unclosed round with a missing attempt (3 of 5 recorded).
    base = ResultsFlow.published_competition()
    competitor = Fixtures.user()
    ctx = ResultsFlow.start_with_participants(base, [%{user: competitor}])
    round_result = ResultsFlow.round_result_for_user(ctx.round.id, competitor.id)

    :ok =
      Enum.reduce(1..3, :ok, fn n, :ok ->
        {:ok, _} =
          Results.record_attempt(ctx.organizer, round_result.id, %{
            attempt_number: n,
            time_cs: 700 + n,
            status: :ok
          })

        :ok
      end)

    assert {:error, :round_incomplete} = Competitions.close_round(ctx.organizer, ctx.round.id)
    version = competition_version(ctx.competition.id)

    assert Results.confirm_publication(ctx.organizer, ctx.competition.id, version) ==
             {:error, :round_incomplete}

    assert Repo.reload!(ctx.competition).data_version == version
    assert Repo.reload!(ctx.competition).status != :closed

    # Missing ENTIRE expected result: an approved participation whose
    # RoundResult row never exists (a state no API path produces — arranged
    # with fixtures) must fail the completeness revalidation.
    ctx2 = publishable_ctx()
    late = Fixtures.user()

    Fixtures.registration(ctx2.competition, late, status: :approved)

    cd = Repo.get!(CompetitionDiscipline, ctx2.round.competition_discipline_id)

    registration =
      Repo.get_by!(CubeMeet.Registrations.Registration,
        competition_id: ctx2.competition.id,
        user_id: late.id
      )

    Fixtures.participation(registration, cd)

    assert {:ok, preview} = Results.prepare_publication(ctx2.organizer, ctx2.competition.id)
    assert preview.ready_to_publish == false
    assert preview.missing_results == [ctx2.round.id]
    assert preview.unclosed_rounds == []

    assert Results.confirm_publication(ctx2.organizer, ctx2.competition.id, preview.data_version) ==
             {:error, :round_incomplete}

    assert Repo.reload!(ctx2.competition).status != :closed

    # The failed confirmation must not have touched derived fields either
    # (calc_before already includes the 5 recording recalculations).
    calc_before =
      Repo.one!(
        from(rr in RoundResult,
          where: rr.id == ^ctx2.round_result.id,
          select: rr.calculation_version
        )
      )

    assert Repo.reload!(ctx2.round_result).calculation_version == calc_before
  end

  test "authorization and version-shape guards; final close forbids writes" do
    ctx = publishable_ctx()
    version = competition_version(ctx.competition.id)

    assert Results.confirm_publication(Fixtures.user(), ctx.competition.id, version) ==
             {:error, :forbidden}

    assert Results.confirm_publication(9_999_999, ctx.competition.id, version) ==
             {:error, :not_found}

    assert Results.confirm_publication(:forged_actor, ctx.competition.id, version) ==
             {:error, :invalid_actor}

    assert Results.confirm_publication(ctx.organizer, 9_999_999, version) == {:error, :not_found}

    assert Results.confirm_publication(ctx.organizer, ctx.competition.id, "x") ==
             {:error, :invalid_version}

    assert Results.confirm_publication(ctx.organizer, ctx.competition.id, 0) ==
             {:error, :invalid_version}

    assert Results.confirm_publication(ctx.organizer, ctx.competition.id, -3) ==
             {:error, :invalid_version}

    assert Results.confirm_publication(ctx.organizer, ctx.competition.id, 1.5) ==
             {:error, :invalid_version}

    assert {:ok, _} = Results.confirm_publication(ctx.organizer, ctx.competition.id, version)

    # Final close guards: no further publication and no further writes.
    assert Results.confirm_publication(ctx.organizer, ctx.competition.id, version + 1) ==
             {:error, :competition_closed}

    assert Results.record_attempt(ctx.organizer, ctx.round_result.id, %{
             attempt_number: 5,
             time_cs: 900,
             status: :ok
           }) == {:error, :round_not_active}

    attempt =
      Repo.one!(from(a in Attempt, where: a.round_result_id == ^ctx.round_result.id, limit: 1))

    assert Results.correct_attempt(ctx.organizer, attempt.id, %{time_cs: 950}, "po uzavření") ==
             {:error, :round_not_active}
  end

  test "configured discipline whose round row is missing blocks publication", %{cache: cache} do
    organizer = Fixtures.organizer()
    d1 = Fixtures.discipline()
    d2 = Fixtures.discipline()

    attrs = Fixtures.valid_competition_attrs() |> Map.put(:discipline_ids, [d1.id, d2.id])
    {:ok, competition} = Competitions.create_competition(organizer, attrs)
    {:ok, competition} = Competitions.publish_competition(organizer, competition.id)

    cd1 =
      Repo.one!(
        from(cd in CompetitionDiscipline,
          where: cd.competition_id == ^competition.id and cd.discipline_id == ^d1.id,
          select: cd
        )
      )

    cd2 =
      Repo.one!(
        from(cd in CompetitionDiscipline,
          where: cd.competition_id == ^competition.id and cd.discipline_id == ^d2.id,
          select: cd
        )
      )

    round1 = Repo.one!(from(r in Round, where: r.competition_discipline_id == ^cd1.id, select: r))
    round2 = Repo.one!(from(r in Round, where: r.competition_discipline_id == ^cd2.id, select: r))

    # Complete and close ONLY d1's round, then delete d2's round row: the
    # configured binding survives, its expected structure is gone.
    competitor = Fixtures.user()

    ResultsFlow.start_with_participants(
      %{organizer: organizer, competition: competition, round: round1, offered_ids: [d1.id]},
      [%{user: competitor}]
    )

    round_result = ResultsFlow.round_result_for_user(round1.id, competitor.id)
    :ok = ResultsFlow.record_all(organizer, round_result, [700, 684, 690, 710, 680])
    {:ok, _} = Competitions.close_round(organizer, round1.id)

    Repo.delete!(round2)

    # Preview is not ready and explains the missing structure.
    assert {:ok, preview} = Results.prepare_publication(organizer, competition.id)
    assert preview.ready_to_publish == false
    assert preview.missing_rounds == [cd2.id]
    assert preview.unclosed_rounds == []
    assert preview.missing_results == []
    assert preview.missing_attempts == []
    assert length(preview.results) == 1

    # Cache the provisional read; a FAILED confirm must not touch it.
    assert {:ok, _} = Results.round_leaderboard(round1.id)
    keys_before = Cachex.keys(cache)

    Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.competition_topic(competition.id))
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.observer_topic())

    version = Repo.reload!(competition).data_version

    calc_before =
      Repo.one!(
        from(rr in RoundResult, where: rr.id == ^round_result.id, select: rr.calculation_version)
      )

    assert Results.confirm_publication(organizer, competition.id, version) ==
             {:error, :round_incomplete}

    # The failure changed nothing: open, no timestamp, same version and
    # derived fields, cache untouched, no events.
    fresh = Repo.reload!(competition)
    assert fresh.status != :closed
    assert fresh.results_published_at == nil
    assert fresh.data_version == version

    stored = Repo.reload!(round_result)
    assert stored.best_time_cs == 680
    assert stored.ranking == 1
    assert stored.calculation_version == calc_before

    assert Cachex.keys(cache) == keys_before
    refute_received {:competition_closed, _}
  end
end
