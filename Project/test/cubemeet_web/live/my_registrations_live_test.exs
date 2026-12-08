defmodule CubeMeetWeb.MyRegistrationsLiveTest do
  use CubeMeetWeb.ConnCase, async: false

  alias CubeMeet.Registrations
  alias CubeMeet.Repo
  alias CubeMeetWeb.UiFixtures

  test "visitors get an honest notice instead of private data", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/moje-prihlasky")

    assert html =~ "Nejprve vyberte herece"
    refute html =~ "Přihlášky —"
  end

  test "actor sees own registrations with statuses and can cancel", %{conn: conn} do
    organizer = UiFixtures.organizer()
    competition = UiFixtures.published(organizer)
    [binding_id] = UiFixtures.binding_ids(competition.id)
    contestant = UiFixtures.user(name: "Můj herec", email: "muj@test.cz")

    registration = UiFixtures.submit(contestant, competition, [binding_id])

    {:ok, view, html} = live(conn, ~p"/moje-prihlasky?actor_id=#{contestant.id}")

    assert html =~ "Přihlášky — Můj herec"
    assert html =~ competition.name
    assert html =~ "Čeká na schválení"

    view |> element("button", "Zrušit") |> render_click()

    assert render(view) =~ "Přihláška byla zrušena."
    assert Repo.get!(Registrations.Registration, registration.id).status == :cancelled
  end

  test "switching actors clears the previous actor's data (no stale privacy leak)", %{conn: conn} do
    organizer = UiFixtures.organizer()
    competition_a = UiFixtures.published(organizer, %{name: "Soutěž A"})
    competition_b = UiFixtures.published(organizer, %{name: "Soutěž B"})
    [binding_a] = UiFixtures.binding_ids(competition_a.id)
    [binding_b] = UiFixtures.binding_ids(competition_b.id)

    user_a = UiFixtures.user(name: "Herec A", email: "a@test.cz")
    user_b = UiFixtures.user(name: "Herec B", email: "b@test.cz")

    UiFixtures.submit(user_a, competition_a, [binding_a])
    UiFixtures.submit(user_b, competition_b, [binding_b])

    {:ok, view, _html} = live(conn, ~p"/moje-prihlasky?actor_id=#{user_a.id}")
    assert render(view) =~ "Soutěž A"
    refute render(view) =~ "Soutěž B"

    # switching is a full HTTP redirect; the new page rebuilds ALL data for
    # the new actor (no stale assigns from the previous one)
    result =
      view
      |> element("#actor-switcher-form")
      |> render_change(%{"actor_id" => UiFixtures.actor_id(user_b)})

    assert {:error, {:redirect, %{to: "/moje-prihlasky?actor_id=" <> _id}}} = result
    {:ok, redirected} = follow_redirect(result, conn)
    assert redirected.resp_body =~ "Soutěž B"
    refute redirected.resp_body =~ "Soutěž A"
  end

  test "result history distinguishes provisional and final", %{conn: conn} do
    organizer = UiFixtures.organizer()
    recorder = UiFixtures.user()
    contestant = UiFixtures.user(name: "Historický", email: "historicky@test.cz")

    %{competition: competition} = UiFixtures.closed_round(organizer, recorder, [contestant])

    {:ok, _view, html} = live(conn, ~p"/moje-prihlasky?actor_id=#{contestant.id}")

    assert html =~ "Historický"
    assert html =~ competition.name
    assert html =~ "Finální"
    assert html =~ "#1"
  end
end
