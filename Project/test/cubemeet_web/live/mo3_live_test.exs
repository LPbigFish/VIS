defmodule CubeMeetWeb.Mo3LiveTest do
  @moduledoc """
  Focused connected-LiveView regressions for the 6×6×6 Mean of Three round
  (scoped amendment): Mo3 labels everywhere (never Ao5/Bo3), the mean as the
  ranked metric, and recording the three attempts through the real recorder
  editor with the mean recomputed live.
  """

  use CubeMeetWeb.ConnCase, async: false

  import Ecto.Query

  alias CubeMeet.Competitions
  alias CubeMeet.Repo
  alias CubeMeetWeb.UiFixtures

  setup do
    organizer = UiFixtures.organizer()
    recorder = UiFixtures.user(name: "Zapisovatel Mo3", email: "zapisovatel-mo3@test.cz")
    contestant = UiFixtures.user(name: "Soutěžící Mo3", email: "soutezici-mo3@test.cz")

    competition = UiFixtures.published(organizer, %{scoring_method: :mean_of_three})
    [binding_id] = UiFixtures.binding_ids(competition.id)
    round = UiFixtures.round_for(competition.id, binding_id)

    registration = UiFixtures.submit(contestant, competition, [binding_id])
    UiFixtures.approve(organizer, registration.id)

    {:ok, _} = Competitions.assign_recorder(organizer.id, round.id, recorder.id)
    {:ok, _} = Competitions.start_round(organizer.id, round.id)

    %{
      organizer: organizer,
      recorder: recorder,
      contestant: contestant,
      competition: competition,
      round: round
    }
  end

  defp result_id(round_id, user_id) do
    Repo.one!(
      from(rr in "round_results",
        join: p in "discipline_participations",
        on: p.id == rr.discipline_participation_id,
        join: reg in "registrations",
        on: reg.id == p.registration_id,
        where: rr.round_id == ^round_id and reg.user_id == ^user_id,
        select: rr.id
      )
    )
  end

  test "recorder records exactly three attempts via the editor with Mo3 labels", %{
    conn: conn,
    round: round,
    recorder: recorder,
    contestant: contestant
  } do
    {:ok, view, html} = live(conn, ~p"/zapis?round=#{round.id}&actor_id=#{recorder.id}")

    # The Mo3 round is labelled as mean-of-three — never Ao5 or Bo3.
    assert html =~ "3 pokusy — průměr ze 3 (Mo3)"
    refute html =~ "Ao5"
    refute html =~ "Bo3"

    view |> element(".recorder-table button", "Zapsat pokus 1") |> render_click()
    view |> element("form[id='attempt-editor-form']") |> render_submit(%{"time" => "7.5"})
    assert render(view) =~ "Zápis pokusu 2 — Soutěžící Mo3"
    view |> element("form[id='attempt-editor-form']") |> render_submit(%{"time" => "8"})
    assert render(view) =~ "Zápis pokusu 3 — Soutěžící Mo3"
    view |> element("form[id='attempt-editor-form']") |> render_submit(%{"time" => "8.5"})

    # All three attempts recorded through the UI → mean (7.5+8+8.5)/3 = 8.00.
    html = render(view)
    assert html =~ "Mo3: 8.00 · best: 7.50"
    refute has_element?(view, "button", "Zapsat pokus")

    persisted =
      Repo.one!(
        from(rr in "round_results",
          where: rr.id == ^result_id(round.id, contestant.id),
          select: {rr.average_time_cs, rr.best_time_cs, rr.result_status}
        )
      )

    assert persisted == {800, 750, "complete"}
  end

  test "competition page shows the Mo3 pill, mean column and mean-based values", %{
    conn: conn,
    round: round,
    contestant: contestant,
    recorder: recorder
  } do
    UiFixtures.record_all(recorder, round.id, contestant.id, 12_000)

    {:ok, _view, html} = live(conn, ~p"/souteze/#{round.competition_id}")

    assert html =~ "Průměr ze 3"
    assert html =~ "Průměr (Mo3)"
    # mean 2:00.01/2:00.02/2:00.03 → 2:00.02, best 2:00.01 — mean ≠ best
    assert html =~ "2:00.02"
    refute html =~ "Nejlepší ze 3"
    refute html =~ "Průměr (Ao5)"
  end

  test "organizer console labels the Mo3 round and the preview shows the mean", %{
    conn: conn,
    round: round,
    organizer: organizer,
    recorder: recorder,
    contestant: contestant
  } do
    UiFixtures.record_all(recorder, round.id, contestant.id, 12_000)
    {:ok, _} = Competitions.close_round(organizer.id, round.id)

    {:ok, _view, html} =
      live(conn, ~p"/organizace/#{round.competition_id}/sprava?actor_id=#{organizer.id}")

    assert html =~ ">Mo3</span>"
    assert html =~ "2:00.02"
  end
end
