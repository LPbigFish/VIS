defmodule CubeMeet.ExportTest do
  @moduledoc """
  Persistent final-results JSON export (S-R8/S-R9): owner-only closed-
  competition export through the `Results` facade, real saved-file bytes
  with the whitelisted payload and unambiguous units, safe repeated
  export, visible retryable storage failure that leaves the closed
  competition and its `data_version` untouched, and download reads of
  existing exports only (never creating one).
  """

  use ExUnit.Case, async: false

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Results, ResultsFlow}
  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Repo

  @migrations Path.join(:code.priv_dir(:cubemeet), "repo/migrations")

  setup do
    # Throwaway WAL SQLite DB per test with a dynamic Repo (the proven
    # publication_test pattern) and an isolated export directory under
    # /tmp/opencode; neither the working DBs nor the project tree are used.
    path = Path.join("/tmp/opencode", "cubemeet-export-#{System.unique_integer([:positive])}.db")
    repo_name = :"export_repo_#{System.unique_integer([:positive])}"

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

    dir = Path.join("/tmp/opencode", "s1-exports-#{System.unique_integer([:positive])}")
    Application.put_env(:cubemeet, :export_dir, dir)

    on_exit(fn ->
      Application.delete_env(:cubemeet, :export_dir)
      File.rm_rf(dir)
    end)

    # Closed competition with one decided Ao5 round through the public facades.
    base = ResultsFlow.published_competition()
    competitor = Fixtures.user()
    ctx = ResultsFlow.start_with_participants(base, [%{user: competitor}])
    round_result = ResultsFlow.round_result_for_user(ctx.round.id, competitor.id)
    ResultsFlow.record_all(ctx.organizer, round_result, [600, 700, 800, 900, 1000])
    {:ok, _} = Competitions.close_round(ctx.organizer, ctx.round.id)

    version =
      Repo.one!(
        from(c in Competition, where: c.id == ^ctx.competition.id, select: c.data_version)
      )

    {:ok, closed} = Results.confirm_publication(ctx.organizer, ctx.competition.id, version)

    %{
      organizer: ctx.organizer,
      competitor: competitor,
      outsider: Fixtures.user(),
      closed: closed,
      round_result: Repo.reload!(round_result),
      dir: dir
    }
  end

  defp version(competition_id) do
    Repo.one!(from(c in Competition, where: c.id == ^competition_id, select: c.data_version))
  end

  test "owner export of a closed competition writes real whitelisted JSON with cs units", %{
    organizer: organizer,
    closed: closed,
    dir: dir,
    round_result: round_result,
    competitor: competitor
  } do
    assert File.exists?(dir) == false

    {:ok, export} = Results.export_final_results(organizer, closed.id)
    assert export.data_version == closed.data_version
    assert export.filename == "competition-#{closed.id}-v#{closed.data_version}.json"
    assert File.exists?(export.path)

    # Export did not touch the closed competition.
    assert version(closed.id) == closed.data_version

    bytes = File.read!(export.path)
    assert bytes =~ ~s("time_unit":"centiseconds")
    payload = Jason.decode!(bytes)

    assert payload["format_version"] == Results.Export.format_version()
    assert payload["competition"]["id"] == closed.id
    assert payload["competition"]["data_version"] == closed.data_version
    assert payload["competition"]["status"] == "closed"

    [discipline] = payload["disciplines"]
    assert is_binary(discipline["discipline_name"])
    [round] = discipline["rounds"]
    [entry] = round["entries"]

    # Saved values equal the persisted final result (integer centiseconds).
    assert entry["user_id"] == competitor.id
    assert entry["best_time_cs"] == round_result.best_time_cs
    assert entry["average_time_cs"] == round_result.average_time_cs
    assert entry["ranking"] == round_result.ranking
    assert entry["result_status"] == Atom.to_string(round_result.result_status)

    # Privacy whitelist: no e-mails, capabilities or audit data anywhere.
    refute bytes =~ "email"
    refute bytes =~ "can_organize"
    refute bytes =~ "previous_values"
    refute bytes =~ "audit"
  end

  test "repeated export of the same final version is safe and complete", %{
    organizer: organizer,
    closed: closed
  } do
    {:ok, first} = Results.export_final_results(organizer, closed.id)
    {:ok, second} = Results.export_final_results(organizer, closed.id)

    assert first.path == second.path
    bytes = File.read!(first.path)
    assert bytes == File.read!(second.path)
    assert String.valid?(bytes)
    assert Jason.decode!(bytes)["format_version"] == Results.Export.format_version()
  end

  test "premature export is refused without creating anything", %{dir: dir} do
    # A published but NOT closed competition, its own owner exporting.
    base = ResultsFlow.published_competition()

    assert {:error, :competition_not_closed} =
             Results.export_final_results(base.organizer, base.competition.id)

    refute File.exists?(dir)
  end

  test "non-owner export is forbidden; unknown competition and actor fail explicitly", %{
    outsider: outsider,
    closed: closed
  } do
    assert {:error, :forbidden} = Results.export_final_results(outsider, closed.id)
    assert {:error, :not_found} = Results.export_final_results(outsider, 987_654_321)
    assert {:error, :invalid_actor} = Results.export_final_results(:nonsense, closed.id)
  end

  test "storage failure is visible, repeatable and leaves DB rows and version unchanged", %{
    organizer: organizer,
    closed: closed
  } do
    # A regular file where the export directory must be created.
    blocker = Path.join(Path.dirname(Results.Export.dir()), "blocker")
    File.write!(blocker, "not a directory")
    on_exit(fn -> File.rm(blocker) end)

    Application.put_env(:cubemeet, :export_dir, Path.join(blocker, "sub"))
    assert {:error, {:storage, _reason}} = Results.export_final_results(organizer, closed.id)

    competition = Repo.get!(Competition, closed.id)
    assert competition.status == :closed
    assert competition.results_published_at == closed.results_published_at
    assert version(closed.id) == closed.data_version

    # Retry after the storage problem is fixed succeeds.
    Application.put_env(:cubemeet, :export_dir, Path.dirname(blocker))
    assert {:ok, export} = Results.export_final_results(organizer, closed.id)
    assert File.exists?(export.path)
  end

  test "download reads an existing saved export only — never creates one", %{
    organizer: organizer,
    closed: closed,
    dir: dir
  } do
    assert {:error, :not_found} = Results.saved_export(closed.id)
    assert {:error, :not_found} = Results.saved_export(987_654_321)
    refute File.exists?(dir)

    {:ok, export} = Results.export_final_results(organizer, closed.id)
    assert {:ok, download} = Results.saved_export(closed.id)
    assert download.path == export.path
    assert download.filename == export.filename
    assert download.data_version == closed.data_version
  end
end
