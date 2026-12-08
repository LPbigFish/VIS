defmodule CubeMeet.MeanOfThreeTest do
  @moduledoc """
  6×6×6 Mean of Three end-to-end through the real contexts (scoped amendment):
  a generated 3-attempt Mo3 round, context recording of exactly 3 attempts
  (4th rejected), closure, publication preview/confirm and the persistent
  JSON export carrying the mean, the format and unambiguous units.
  """

  use CubeMeet.DataCase, async: false

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Results}
  alias CubeMeet.Competitions.Round
  alias CubeMeet.ResultsFlow
  alias CubeMeet.Repo

  setup do
    base = ResultsFlow.published_competition(scoring_method: :mean_of_three)

    participants = [
      %{user: Fixtures.user(name: "Mo3 A", email: "mo3-a@test.cz")},
      %{user: Fixtures.user(name: "Mo3 B", email: "mo3-b@test.cz")}
    ]

    %{base: ResultsFlow.start_with_participants(base, participants)}
  end

  test "a Mo3 discipline generates exactly one 3-attempt final round" do
    round = ResultsFlow.published_competition(scoring_method: :mean_of_three).round
    assert {round.format, round.attempt_count} == {:mean_of_three, 3}
    assert Round.attempt_count_for(round.format) == 3
  end

  test "recording three attempts computes mean/best/ranking for every participant", %{
    base: %{round: round, participants: participants, organizer: organizer}
  } do
    record(organizer, round, List.first(participants).user.id, [12_000, 15_000, 18_000])
    record(organizer, round, List.last(participants).user.id, [12_000, 13_000, 14_000])

    a = ResultsFlow.round_result_for_user(round.id, List.first(participants).user.id)
    b = ResultsFlow.round_result_for_user(round.id, List.last(participants).user.id)

    # Mean of ALL three: (12+15+18)/3 = 15.00 vs (12+13+14)/3 = 13.00 — the
    # lower mean ranks first (not Bo3's best); equal keys would share rank 1.
    assert {a.average_time_cs, a.best_time_cs, a.result_status} == {15_000, 12_000, :complete}
    assert {b.average_time_cs, b.best_time_cs, b.result_status} == {13_000, 12_000, :complete}
    assert {a.ranking, b.ranking} == {2, 1}
  end

  test "a fourth attempt is rejected by the context and stays absent", %{
    base: %{round: round, participants: participants, organizer: organizer}
  } do
    participant = List.first(participants)
    record(organizer, round, participant.user.id, [12_000, 15_000, 18_000])
    result = ResultsFlow.round_result_for_user(round.id, participant.user.id)

    assert {:error, %Ecto.Changeset{errors: [attempt_number: _]}} =
             Results.record_attempt(organizer, result.id, %{
               attempt_number: 4,
               time_cs: 10_000,
               status: :ok
             })

    refute Repo.exists?(
             from(a in "attempts",
               where: a.round_result_id == ^result.id and a.attempt_number == 4,
               select: a.id
             )
           )
  end

  test "DNF/DNS invalidate the Mo3 mean but keep the best valid single", %{
    base: %{round: round, participants: participants, organizer: organizer}
  } do
    result = ResultsFlow.round_result_for_user(round.id, List.first(participants).user.id)

    Enum.each(
      [
        %{attempt_number: 1, time_cs: 12_000, status: :ok},
        %{attempt_number: 2, time_cs: 9_000, status: :dnf},
        %{attempt_number: 3, status: :dns}
      ],
      fn attrs -> {:ok, _} = Results.record_attempt(organizer, result.id, attrs) end
    )

    reloaded = Repo.reload(result)

    assert {reloaded.result_status, reloaded.average_time_cs, reloaded.best_time_cs} ==
             {:dnf, nil, 12_000}
  end

  test "closure, publication and export roundtrip the Mo3 mean and format", %{
    base: %{
      competition: competition,
      round: round,
      participants: participants,
      organizer: organizer
    }
  } do
    Enum.each(participants, fn participant ->
      record(organizer, round, participant.user.id, [12_000, 15_000, 18_000])
    end)

    {:ok, _} = Competitions.close_round(organizer, round.id)

    {:ok, preview} = Results.prepare_publication(organizer, competition.id)
    assert preview.ready_to_publish
    assert preview.missing_attempts == []

    {:ok, closed} = Results.confirm_publication(organizer, competition.id, preview.data_version)
    assert closed.status == :closed

    dir = Path.join("/tmp/opencode", "cubemeet-mo3-exports-#{Fixtures.unique()}")
    Application.put_env(:cubemeet, :export_dir, dir)
    on_exit(fn -> Application.delete_env(:cubemeet, :export_dir) end)

    # Persistent JSON export: mean values + mean_of_three format + time units.
    {:ok, export} = Results.export_final_results(organizer, competition.id)
    assert File.exists?(export.path)

    body = File.read!(export.path)
    assert body =~ ~s("format":"mean_of_three")
    assert body =~ ~s("average_time_cs":15000)
    assert body =~ ~s("time_unit":"centiseconds")
  end

  defp record(recorder, round, user_id, times) do
    result = ResultsFlow.round_result_for_user(round.id, user_id)
    ResultsFlow.record_all(recorder, result, times)
  end
end
