defmodule CubeMeet.PublicResultsTest do
  @moduledoc """
  UC10 public read models through the `Results` facade against real context
  writes (R16/R20/R25): provisional leaderboard, per-discipline aggregates,
  user history, privacy (no private fields), drafts invisible, conventional
  missing-row errors and DNF/DNS/tie presentation. Cache coherence is
  verified through the facade: hits, post-write invalidation and refill at
  the new version with old keys never served.
  """

  use ExUnit.Case, async: false

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Results, ResultsFlow}
  alias CubeMeet.Competitions.{Competition, CompetitionDiscipline, Round}
  alias CubeMeet.Repo

  @migrations Path.join(:code.priv_dir(:cubemeet), "repo/migrations")

  @entry_keys [:user_id, :user_name, :best_time_cs, :average_time_cs, :ranking, :result_status]

  setup do
    # Throwaway WAL SQLite DB per test with a dynamic Repo (the proven
    # attempt_concurrency pattern): the app observer's best-effort rebuilds
    # then read the same DB without sandbox/ownership read-write conflicts,
    # and no test state leaks into the shared working databases.
    path =
      Path.join(System.tmp_dir!(), "cubemeet-pubread-#{System.unique_integer([:positive])}.db")

    repo_name = :"pubread_repo_#{System.unique_integer([:positive])}"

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

  defp running_round do
    base = ResultsFlow.published_competition()
    competitor = Fixtures.user()
    base = ResultsFlow.start_with_participants(base, [%{user: competitor}])

    round_result = ResultsFlow.round_result_for_user(base.round.id, competitor.id)

    Map.merge(base, %{competitor: competitor, round_result: round_result})
  end

  defp competition_version(competition_id) do
    Repo.one!(from(c in Competition, where: c.id == ^competition_id, select: c.data_version))
  end

  test "provisional leaderboard: computed entries, version, privacy", %{cache: cache} do
    ctx = running_round()
    :ok = ResultsFlow.record_all(ctx.organizer, ctx.round_result, [700, 684, 690, 710, 680])
    version = competition_version(ctx.competition.id)

    assert {:ok, snapshot} = Results.round_leaderboard(ctx.round.id)
    assert snapshot.version == version
    assert snapshot.data.round_id == ctx.round.id
    assert snapshot.data.competition_id == ctx.competition.id
    assert snapshot.data.format == :average_of_five
    assert snapshot.data.status == :running
    assert snapshot.data.final == false

    assert [entry] = snapshot.data.entries
    assert entry.user_id == ctx.competitor.id
    assert is_binary(entry.user_name)
    assert entry.best_time_cs == 680
    assert entry.average_time_cs == 691
    assert entry.ranking == 1
    assert entry.result_status == :complete

    # Privacy: exactly the public fields, never email/capabilities/audit.
    assert MapSet.new(Map.keys(entry)) == MapSet.new(@entry_keys)
    refute Map.has_key?(snapshot.data, :email)

    assert {:ok, %{version: ^version}} =
             Cachex.get(cache, "results:round:#{ctx.round.id}:v#{version}")
  end

  test "per-discipline competition aggregate mirrors the round leaderboard", %{cache: cache} do
    ctx = running_round()
    :ok = ResultsFlow.record_all(ctx.organizer, ctx.round_result, [700, 684, 690, 710, 680])
    version = competition_version(ctx.competition.id)

    assert {:ok, aggregate} = Results.competition_results(ctx.competition.id)
    assert aggregate.version == version
    assert aggregate.data.competition_id == ctx.competition.id
    assert aggregate.data.final == false

    assert [%{discipline_id: id, discipline_name: name, rounds: [round_data]}] =
             aggregate.data.disciplines

    assert is_integer(id) and is_binary(name)
    assert round_data.round_id == ctx.round.id
    assert round_data.format == :average_of_five
    assert [entry] = round_data.entries
    assert entry.best_time_cs == 680

    assert {:ok, %{data: %{disciplines: [_]}}} =
             Cachex.get(cache, "results:competition:#{ctx.competition.id}:v#{version}")
  end

  test "DNF and DNS are valid states, ranked after valid results (shared rank)" do
    base = ResultsFlow.published_competition()
    ok_user = Fixtures.user()
    dnf_user = Fixtures.user()
    dns_user = Fixtures.user()

    ctx =
      ResultsFlow.start_with_participants(base, [
        %{user: ok_user},
        %{user: dnf_user},
        %{user: dns_user}
      ])

    ok_rr = ResultsFlow.round_result_for_user(ctx.round.id, ok_user.id)
    dnf_rr = ResultsFlow.round_result_for_user(ctx.round.id, dnf_user.id)
    dns_rr = ResultsFlow.round_result_for_user(ctx.round.id, dns_user.id)

    :ok = ResultsFlow.record_all(ctx.organizer, ok_rr, [700, 684, 690, 710, 680])
    :ok = ResultsFlow.record_all(ctx.organizer, dnf_rr, [1000, 1100, 1200, 1300, 1400], :dnf)
    :ok = ResultsFlow.record_all(ctx.organizer, dns_rr, Enum.to_list(1..5), :dns)

    assert {:ok, snapshot} = Results.round_leaderboard(ctx.round.id)

    by_status = Map.new(snapshot.data.entries, fn e -> {e.result_status, e} end)
    assert by_status[:complete].ranking == 1
    # DNF/DNS have no valid single: shared rank right after valid (§11).
    assert by_status[:dnf].ranking == 2
    assert by_status[:dns].ranking == 2
    assert by_status[:dns].best_time_cs == nil
  end

  test "ties share the leading rank in public entries" do
    base = ResultsFlow.published_competition()
    first = Fixtures.user()
    second = Fixtures.user()

    ctx = ResultsFlow.start_with_participants(base, [%{user: first}, %{user: second}])

    rr1 = ResultsFlow.round_result_for_user(ctx.round.id, first.id)
    rr2 = ResultsFlow.round_result_for_user(ctx.round.id, second.id)

    :ok = ResultsFlow.record_all(ctx.organizer, rr1, Enum.to_list(700..704))
    :ok = ResultsFlow.record_all(ctx.organizer, rr2, Enum.to_list(700..704))

    assert {:ok, snapshot} = Results.round_leaderboard(ctx.round.id)
    assert [%{ranking: 1}, %{ranking: 1}] = snapshot.data.entries
  end

  test "drafts do not exist publicly; missing rows are conventional :not_found" do
    organizer = Fixtures.organizer()
    discipline = Fixtures.discipline()

    attrs = Fixtures.valid_competition_attrs() |> Map.put(:discipline_ids, [discipline.id])
    {:ok, draft} = Competitions.create_competition(organizer, attrs)

    # A draft competition has no published rounds; arrange a round row for
    # the draft (reusing its existing discipline binding) so the gate —
    # not row absence — proves the privacy rule.
    cd =
      Repo.one!(from(cdt in CompetitionDiscipline, where: cdt.competition_id == ^draft.id))

    draft_round = Fixtures.round(cd, draft)

    assert Results.round_leaderboard(draft_round.id) == {:error, :not_found}
    assert Results.competition_results(draft.id) == {:error, :not_found}
    assert Results.round_leaderboard(9_999_999) == {:error, :not_found}
    assert Results.competition_results(9_999_999) == {:error, :not_found}
  end

  test "user history: live read with version and finality, privacy, actor errors" do
    ctx = running_round()
    :ok = ResultsFlow.record_all(ctx.organizer, ctx.round_result, [700, 684, 690, 710, 680])

    assert {:ok, [entry]} = Results.user_results(ctx.competitor)
    assert entry.competition_id == ctx.competition.id
    assert entry.competition_name == ctx.competition.name
    assert entry.final == false
    assert entry.data_version > 0
    assert entry.round_id == ctx.round.id
    assert entry.best_time_cs == 680
    assert entry.ranking == 1
    assert MapSet.new(Map.keys(entry)) |> MapSet.disjoint?(MapSet.new([:email, :can_organize]))

    assert Results.user_results(9_999_999) == {:error, :not_found}
    assert Results.user_results(:forged_actor) == {:error, :invalid_actor}
  end

  test "cache coherence through facade reads: hit, invalidation after writes, refill", %{
    cache: cache
  } do
    ctx = running_round()
    prefix = "results:round:#{ctx.round.id}:"

    assert {:ok, first} = Results.round_leaderboard(ctx.round.id)
    v1 = first.version
    assert {:ok, _} = Cachex.get(cache, prefix <> "v#{v1}")

    # A committed write bumps the version and invalidates; the next read
    # refills under the NEW version and the old key is never served again.
    assert {:ok, _} =
             Results.record_attempt(ctx.organizer, ctx.round_result.id, %{
               attempt_number: 1,
               time_cs: 684,
               status: :ok
             })

    assert {:ok, second} = Results.round_leaderboard(ctx.round.id)
    v2 = second.version
    assert v2 == v1 + 1
    assert [%{best_time_cs: 684}] = second.data.entries
    assert {:ok, nil} = Cachex.get(cache, prefix <> "v#{v1}")

    assert {:ok, %{version: ^v2, data: %{entries: [%{best_time_cs: 684}]}}} =
             Cachex.get(cache, prefix <> "v#{v2}")
  end
end
