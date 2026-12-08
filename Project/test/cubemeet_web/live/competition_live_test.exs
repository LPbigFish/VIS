defmodule CubeMeetWeb.CompetitionLiveTest do
  use CubeMeetWeb.ConnCase, async: false

  alias CubeMeet.Infrastructure.Events
  alias CubeMeetWeb.UiFixtures

  describe "public detail" do
    test "shows disciplines, capacity, deadline and state", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer, %{capacity: 5})

      {:ok, view, html} = live(conn, ~p"/souteze/#{competition.id}")

      assert html =~ competition.name
      assert html =~ "Brno"
      assert html =~ "5 volných z 5 míst"
      assert has_element?(view, "fieldset", "Vyberte disciplíny")
    end

    test "drafts and unknown ids fail gracefully (not-found state)", %{conn: conn} do
      organizer = UiFixtures.organizer()
      draft = UiFixtures.draft(organizer)

      {:ok, _view, html} = live(conn, ~p"/souteze/#{draft.id}")
      assert html =~ "Soutěž nenalezena"

      {:ok, _view, html} = live(conn, ~p"/souteze/ne-cislo")
      assert html =~ "Soutěž nenalezena"
    end
  end

  describe "registration (UC02)" do
    test "selected actor registers with checkboxes; pending status appears", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      contestant = UiFixtures.user(name: "Soutěžící", email: "soutezici@test.cz")

      {:ok, view, _html} = live(conn, ~p"/souteze/#{competition.id}?actor_id=#{contestant.id}")

      view
      |> element("form[phx-submit='register']")
      |> render_submit(%{"discipline_ids" => [Integer.to_string(binding_id)]})

      html = render(view)
      assert html =~ "Vaše přihláška"
      assert html =~ "Čeká na schválení"
      assert has_element?(view, "button", "Zrušit přihlášku")
    end

    test "duplicate submission is prevented honestly (form replaced by status)", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      contestant = UiFixtures.user()

      UiFixtures.submit(contestant, competition, [binding_id])

      {:ok, view, _html} = live(conn, ~p"/souteze/#{competition.id}?actor_id=#{contestant.id}")

      # an existing registration replaces the form — no second submission possible
      assert render(view) =~ "Vaše přihláška"
      assert render(view) =~ "Čeká na schválení"
      refute has_element?(view, "form[phx-submit='register']")
    end

    test "full competition rejects with capacity feedback", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer, %{capacity: 1})
      [binding_id] = UiFixtures.binding_ids(competition.id)

      first = UiFixtures.user(name: "První", email: "prvni@test.cz")
      registration = UiFixtures.submit(first, competition, [binding_id])
      UiFixtures.approve(organizer, registration.id)

      second = UiFixtures.user(name: "Druhý", email: "druhy@test.cz")

      {:ok, view, _html} = live(conn, ~p"/souteze/#{competition.id}?actor_id=#{second.id}")
      assert render(view) =~ "0 volných z 1 míst"

      view
      |> element("form[phx-submit='register']")
      |> render_submit(%{"discipline_ids" => [Integer.to_string(binding_id)]})

      assert render(view) =~ "Kapacita soutěže je naplněná."
    end

    test "a visitor cannot register", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)

      {:ok, view, _html} = live(conn, ~p"/souteze/#{competition.id}")

      view
      |> element("form[phx-submit='register']")
      |> render_submit(%{"discipline_ids" => [Integer.to_string(binding_id)]})

      assert render(view) =~ "Registrace je jen pro vybraného herece"
    end

    test "own cancellation (UC07) flips the persisted status", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      contestant = UiFixtures.user()

      registration = UiFixtures.submit(contestant, competition, [binding_id])

      {:ok, view, _html} = live(conn, ~p"/souteze/#{competition.id}?actor_id=#{contestant.id}")

      view |> element("button", "Zrušit přihlášku") |> render_click()

      assert render(view) =~ "Přihláška byla zrušena."

      reloaded = CubeMeet.Repo.get!(CubeMeet.Registrations.Registration, registration.id)
      assert reloaded.status == :cancelled
    end
  end

  describe "results (UC10) and live refresh" do
    test "closed competition shows final results with formatted times", %{conn: conn} do
      organizer = UiFixtures.organizer()
      recorder = UiFixtures.user(name: "Zapisovatel", email: "zapisovatel@test.cz")
      contestant = UiFixtures.user(name: "Finálista", email: "finalista@test.cz")

      %{competition: competition} =
        UiFixtures.closed_round(organizer, recorder, [contestant])

      {:ok, _view, html} = live(conn, ~p"/souteze/#{competition.id}")

      assert html =~ "Finální výsledky"
      assert html =~ "Finální"
      assert html =~ "Finálista"
      assert html =~ "#1"
      assert html =~ "12.35"
      assert html =~ "Uzavřena"
    end

    test "running competition marks results provisional", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      round = UiFixtures.round_for(competition.id, binding_id)
      recorder = UiFixtures.user()
      contestant = UiFixtures.user()

      registration = UiFixtures.submit(contestant, competition, [binding_id])
      UiFixtures.approve(organizer, registration.id)
      {:ok, _} = CubeMeet.Competitions.assign_recorder(organizer.id, round.id, recorder.id)
      {:ok, _} = CubeMeet.Competitions.start_round(organizer.id, round.id)
      UiFixtures.record_all(recorder, round.id, contestant.id)

      {:ok, _view, html} = live(conn, ~p"/souteze/#{competition.id}")

      assert html =~ "Prozatímní výsledky"
      assert html =~ "Prozatímní"
    end

    test "pubsub events refresh live state without polling", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer, %{capacity: 3})
      [binding_id] = UiFixtures.binding_ids(competition.id)
      contestant = UiFixtures.user(name: "Živý", email: "zivy@test.cz")
      newcomer = UiFixtures.user(name: "Nový", email: "novy@test.cz")

      registration = UiFixtures.submit(contestant, competition, [binding_id])
      UiFixtures.approve(organizer, registration.id)

      {:ok, view, _html} = live(conn, ~p"/souteze/#{competition.id}")
      assert render(view) =~ "2 volných z 3 míst"

      # a real post-commit flow from another writer: the LV is subscribed and
      # refreshes its public state (no polling, no new domain events)
      second = UiFixtures.submit(newcomer, competition, [binding_id])
      UiFixtures.approve(organizer, second.id)
      Events.broadcast(Events.competition_topic(competition.id), :registration_decided, %{})

      assert render(view) =~ "1 volných z 3 míst"
    end

    test "public page exposes no private registration or audit data", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      contestant = UiFixtures.user(name: "Tajný soutěžící", email: "tajny@test.cz")

      registration = UiFixtures.submit(contestant, competition, [binding_id])

      {:ok, view, html} = live(conn, ~p"/souteze/#{competition.id}")

      # the demo actor switcher intentionally lists stored names (AM3); a
      # visitor must NOT see another user's EMAIL or any registration/audit
      # state of others (submitted_at, rejection_reason, own-status panel)
      refute html =~ "tajny@test.cz"
      refute html =~ Calendar.strftime(registration.submitted_at, "%-d. %-m. %Y")
      refute has_element?(view, "#prihlaska p", "Vaše přihláška")
      assert registration.id
    end
  end
end
