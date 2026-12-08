defmodule CubeMeetWeb.OrganizerDashboardLiveTest do
  use CubeMeetWeb.ConnCase, async: false

  alias CubeMeetWeb.UiFixtures

  test "visitors and non-organizers get an explicit blocked panel", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/organizace")
    assert html =~ "Správa soutěží je jen pro organizátory"

    non_organizer = UiFixtures.user(name: "Obyčejný", email: "obycejny@test.cz")
    {:ok, _view, html} = live(conn, ~p"/organizace?actor_id=#{non_organizer.id}")
    assert html =~ "Tento herec není organizátor"
  end

  test "organizer sees drafts and published competitions in ALL states", %{conn: conn} do
    organizer = UiFixtures.organizer()
    draft = UiFixtures.draft(organizer)
    published = UiFixtures.published(organizer)

    {:ok, view, html} = live(conn, ~p"/organizace?actor_id=#{organizer.id}")

    assert html =~ draft.name
    assert html =~ published.name
    assert html =~ "Koncept"
    assert has_element?(view, "a[href='/organizace/#{draft.id}/uprava']")
    assert has_element?(view, "a[href='/organizace/#{published.id}/sprava']")
  end

  test "foreign competitions are not listed", %{conn: conn} do
    organizer = UiFixtures.organizer()
    own = UiFixtures.published(organizer, %{name: "Vlastní soutěž organizátora"})
    foreign = UiFixtures.organizer(name: "Cizí organizátor", email: "cizi@test.cz")
    _foreign_competition = UiFixtures.published(foreign, %{name: "Cizí soutěž tajná"})

    {:ok, _view, html} = live(conn, ~p"/organizace?actor_id=#{organizer.id}")
    assert html =~ "Vlastní soutěž organizátora"
    refute html =~ "Cizí soutěž tajná"
    assert own.id
  end
end
