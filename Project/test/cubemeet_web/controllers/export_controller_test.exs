defmodule CubeMeetWeb.ExportControllerTest do
  @moduledoc """
  Browser GET download of a saved final-results export over the real
  endpoint pipeline: 200 with the saved file's exact bytes once exported,
  404 (standard web error page) with NO file, directory or export created
  for a missing export, an unknown id, a malformed id or a non-closed
  competition.
  """

  use CubeMeetWeb.ConnCase, async: false

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Results, ResultsFlow}
  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Infrastructure.ResultsObserver
  alias CubeMeet.Repo

  setup do
    dir = Path.join("/tmp/opencode", "s1-export-ctrl-#{System.unique_integer([:positive])}")
    Application.put_env(:cubemeet, :export_dir, dir)

    on_exit(fn ->
      Application.delete_env(:cubemeet, :export_dir)
      File.rm_rf(dir)
    end)

    # Closed competition with one decided Ao5 round through the facades.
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

    # The supervised observer rebuilds against the shared sandbox pool; wait
    # for it to go idle inside this test's ownership window so teardown
    # never breaks an in-flight rebuild.
    ResultsObserver.sync()

    %{closed: closed, organizer: ctx.organizer, dir: dir}
  end

  test "GET downloads the already-saved export bytes", %{closed: closed, organizer: organizer} do
    {:ok, export} = Results.export_final_results(organizer, closed.id)

    conn =
      build_conn()
      |> get("/souteze/#{closed.id}/export")

    assert conn.status == 200
    assert get_resp_header(conn, "content-type") |> List.first() =~ "application/json"
    assert get_resp_header(conn, "content-disposition") |> List.first() =~ export.filename
    assert response(conn, 200) == File.read!(export.path)
  end

  test "GET with a missing export is 404 and creates nothing", %{closed: closed, dir: dir} do
    conn = build_conn() |> get("/souteze/#{closed.id}/export")

    assert conn.status == 404
    refute File.exists?(dir)
  end

  test "GET for unknown, malformed ids and non-closed competitions is 404", %{dir: dir} do
    assert build_conn() |> get("/souteze/987654/export") |> response(404)
    assert build_conn() |> get("/souteze/not-a-number/export") |> response(404)

    # A published (not closed) competition never has a downloadable export.
    base = ResultsFlow.published_competition()
    assert build_conn() |> get("/souteze/#{base.competition.id}/export") |> response(404)

    refute File.exists?(dir)
  end
end
