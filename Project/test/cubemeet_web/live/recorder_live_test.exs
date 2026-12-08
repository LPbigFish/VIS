defmodule CubeMeetWeb.RecorderLiveTest do
  @moduledoc "Focused recorder journeys (T9): modifiers, invalid/duplicate, correction+audit, guards, live refresh."

  use CubeMeetWeb.ConnCase, async: false

  import Ecto.Query

  alias CubeMeet.Competitions
  alias CubeMeet.Repo
  alias CubeMeet.Results
  alias CubeMeetWeb.UiFixtures

  setup do
    organizer = UiFixtures.organizer()
    recorder = UiFixtures.user(name: "Zapisovatel T9", email: "zapisovatel-t9@test.cz")
    contestant = UiFixtures.user(name: "Soutěžící T9", email: "soutezici-t9@test.cz")

    competition = UiFixtures.published(organizer)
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

  defp zapis_path(round, actor), do: ~p"/zapis?round=#{round.id}&actor_id=#{actor.id}"

  defp result_id(round_id, user_id) do
    Repo.one!(
      from(rr in Results.RoundResult,
        join: p in "discipline_participations",
        on: p.id == rr.discipline_participation_id,
        join: reg in "registrations",
        on: reg.id == p.registration_id,
        where: rr.round_id == ^round_id and reg.user_id == ^user_id,
        select: rr.id
      )
    )
  end

  defp attempt(round_result_id, n) do
    Repo.one!(
      from(a in Results.Attempt,
        where: a.round_result_id == ^round_result_id and a.attempt_number == ^n
      )
    )
  end

  # The ONE shared editor renders below the single responsive table.
  defp open_editor(view) do
    view |> element(".recorder-table button", "Zapsat pokus 1") |> render_click()
    assert render(view) =~ "Zápis pokusu 1 — Soutěžící T9"
  end

  defp submit_time(view, value) do
    view
    |> element("form[id='attempt-editor-form']")
    |> render_submit(%{"time" => value})
  end

  defp modifier(view, label), do: element(view, "form[id='attempt-editor-form'] button", label)

  test "completed Bo3 summary displays the best single", %{
    conn: conn,
    organizer: organizer,
    recorder: recorder,
    contestant: contestant
  } do
    competition = UiFixtures.published(organizer, %{scoring_method: :best_of_three})
    [binding_id] = UiFixtures.binding_ids(competition.id)
    round = UiFixtures.round_for(competition.id, binding_id)
    registration = UiFixtures.submit(contestant, competition, [binding_id])
    UiFixtures.approve(organizer, registration.id)
    {:ok, _} = Competitions.assign_recorder(organizer.id, round.id, recorder.id)
    {:ok, _} = Competitions.start_round(organizer.id, round.id)

    {:ok, view, _} = live(conn, zapis_path(round, recorder))
    open_editor(view)
    Enum.each(["10.01", "10.02", "10.03"], &submit_time(view, &1))
    html = render(view)
    assert html =~ "Bo3: 10.01 · best: 10.01"
    refute html =~ "Bo3: —"
  end

  test "records next missing attempts with OK/+2/DNF/DNS modifiers (UC04)", %{
    conn: conn,
    round: round,
    recorder: recorder,
    contestant: contestant
  } do
    rr_id = result_id(round.id, contestant.id)

    {:ok, view, _html} = live(conn, zapis_path(round, recorder))
    open_editor(view)

    submit_time(view, "7.5")
    assert render(view) =~ "Pokus 1 byl zapsán."
    assert attempt(rr_id, 1).time_cs == 750
    assert attempt(rr_id, 1).status == :ok

    # the editor re-opens at the next missing attempt; +2 stores the penalty
    assert render(view) =~ "Zápis pokusu 2 — Soutěžící T9"
    view |> modifier("+2") |> render_click()
    submit_time(view, "6.84")
    assert attempt(rr_id, 2).time_cs == 684
    assert attempt(rr_id, 2).penalty_seconds == 2

    view |> modifier("DNF") |> render_click()
    submit_time(view, "")
    assert attempt(rr_id, 3).status == :dnf
    assert is_nil(attempt(rr_id, 3).time_cs)

    view |> modifier("DNS") |> render_click()
    submit_time(view, "6.00")
    assert attempt(rr_id, 4).status == :dns
    assert is_nil(attempt(rr_id, 4).time_cs)
  end

  test "invalid input is preserved with feedback; duplicate never overwrites", %{
    conn: conn,
    round: round,
    recorder: recorder,
    contestant: contestant
  } do
    rr_id = result_id(round.id, contestant.id)

    {:ok, view, _html} = live(conn, zapis_path(round, recorder))
    open_editor(view)

    html = submit_time(view, "abc")
    assert html =~ "Neplatný čas"
    assert html =~ ~s(value="abc")
    refute Repo.exists?(from(a in Results.Attempt, where: a.round_result_id == ^rr_id))

    submit_time(view, "6.5")
    assert attempt(rr_id, 1).time_cs == 650

    # stale editor racing a background write: the duplicate is rejected and
    # the saved value stays untouched (correction route is shown instead)
    {:ok, _} =
      Results.record_attempt(recorder.id, rr_id, %{attempt_number: 2, time_cs: 400, status: :ok})

    html = submit_time(view, "9.99")

    assert html =~ "Pokus už je zapsaný"
    assert attempt(rr_id, 1).time_cs == 650
    assert attempt(rr_id, 2).time_cs == 400
  end

  test "correction requires a non-blank reason and shows the real audit (UC09)", %{
    conn: conn,
    round: round,
    recorder: recorder,
    contestant: contestant
  } do
    rr_id = result_id(round.id, contestant.id)

    {:ok, attempt1} =
      Results.record_attempt(recorder.id, rr_id, %{attempt_number: 1, time_cs: 700, status: :ok})

    {:ok, view, _html} = live(conn, zapis_path(round, recorder))

    view |> element(".recorder-table button", "Opravit") |> render_click()
    assert render(view) =~ "Potvrzení opravy uloženého pokusu"
    assert render(view) =~ "7.00"
    assert render(view) =~ "Auditní historie pokusu"

    html =
      view
      |> element("form[id='attempt-editor-form']")
      |> render_submit(%{
        "attempt_id" => Integer.to_string(attempt1.id),
        "reason" => "  ",
        "time" => "5.55"
      })

    assert html =~ "Důvod opravy je povinný"
    assert Repo.get!(Results.Attempt, attempt1.id).time_cs == 700

    html =
      view
      |> element("form[id='attempt-editor-form']")
      |> render_submit(%{
        "attempt_id" => Integer.to_string(attempt1.id),
        "reason" => "Chybné čtení",
        "time" => "5.55"
      })

    assert html =~ "Pokus 1 byl opraven."
    assert Repo.get!(Results.Attempt, attempt1.id).time_cs == 555
    assert render(view) =~ "Chybné čtení"

    {:ok, %{changes: changes}} = Results.attempt_history(recorder.id, attempt1.id)

    assert [%{change_type: :created}, %{change_type: :corrected, reason: "Chybné čtení"}] =
             changes
  end

  test "guards: visitor blocked, unassigned actor has no rounds, forged target rejected, owner is not recorder",
       %{
         conn: conn,
         round: round,
         organizer: organizer,
         recorder: recorder,
         contestant: contestant
       } do
    rr_id = result_id(round.id, contestant.id)

    {:ok, _view, html} = live(conn, "/zapis")
    assert html =~ "Zápis není dostupný"

    stranger = UiFixtures.user(name: "Cizí", email: "cizi-t9@test.cz")
    {:ok, _view, html} = live(conn, zapis_path(round, stranger))
    assert html =~ "Žádná pověřená kola"

    assert {:error, :not_recorder} =
             Results.record_attempt(stranger.id, rr_id, %{
               attempt_number: 1,
               time_cs: 100,
               status: :ok
             })

    # owning the competition never implies recording rights
    assert {:error, :not_recorder} =
             Results.record_attempt(organizer.id, rr_id, %{
               attempt_number: 1,
               time_cs: 100,
               status: :ok
             })

    # forged event from the recorder's own page with a foreign target is rejected
    {:ok, view, _html} = live(conn, zapis_path(round, recorder))
    open_editor(view)

    html =
      view
      |> element("form[id='attempt-editor-form']")
      |> render_submit(%{
        "time" => "5.00",
        "round_result_id" => "999999",
        "attempt_number" => "1"
      })

    assert html =~ "Neplatný cílový pokus."
    refute Repo.exists?(from(a in Results.Attempt, where: a.round_result_id == ^rr_id))
  end

  test "closed competition is listed but not writable; round events refresh the view live", %{
    conn: conn,
    round: round,
    recorder: recorder,
    contestant: contestant,
    organizer: organizer
  } do
    rr_id = result_id(round.id, contestant.id)
    {:ok, view, _html} = live(conn, zapis_path(round, recorder))

    # live: the real post-commit broadcast refreshes attempts/ranks
    {:ok, _} =
      Results.record_attempt(recorder.id, rr_id, %{attempt_number: 1, time_cs: 999, status: :ok})

    assert render(view) =~ "9.99"

    # closed competition: round still assigned, honest read-only + rejected writes
    %{round: closed_round} = UiFixtures.closed_round(organizer, recorder, [contestant])
    {:ok, view, _html} = live(conn, zapis_path(closed_round, recorder))

    assert render(view) =~ "Soutěž je uzavřená."
    refute has_element?(view, "button", "Zapsat pokus")

    closed_rr =
      Repo.one!(
        from(rr in Results.RoundResult, where: rr.round_id == ^closed_round.id, select: rr.id)
      )

    # publication closes the round too, so writes are rejected by the honest guard
    assert {:error, :round_not_active} =
             Results.record_attempt(recorder.id, closed_rr, %{
               attempt_number: 1,
               time_cs: 100,
               status: :ok
             })
  end
end
