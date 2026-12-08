defmodule CubeMeetWeb.CatalogLiveTest do
  use CubeMeetWeb.ConnCase, async: false

  alias CubeMeet.Competitions
  alias CubeMeetWeb.UiFixtures

  describe "public catalog (real DB data)" do
    test "lists public competitions with capacity, never drafts", %{conn: conn} do
      organizer = UiFixtures.organizer()
      published = UiFixtures.published(organizer, %{capacity: 8})
      draft = UiFixtures.draft(organizer)

      {:ok, view, html} = live(conn, ~p"/")

      assert has_element?(view, "#competition-card-#{published.id}")
      assert html =~ published.name
      assert html =~ "Volná místa: 8"
      # the ACTUAL seeded draft (its own unique name) must be absent
      refute html =~ draft.name
      assert html =~ "Strana 1"
      refute has_element?(view, "a", "Další ›")
    end

    test "status tabs filter over the complete data", %{conn: conn} do
      organizer = UiFixtures.organizer()
      running = start_running(organizer)

      {:ok, view, _html} = live(conn, ~p"/")
      assert has_element?(view, "#competition-card-#{running.id}")

      {:ok, _view, html} = live(conn, ~p"/?status=running")
      assert html =~ running.name
      assert html =~ "Probíhá"

      {:ok, _view, html} = live(conn, ~p"/?status=closed")
      refute html =~ running.name
    end

    test "advanced search/discipline/date filters are intentionally removed", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/")

      refute html =~ "Hledat turnaj"
      refute html =~ "Všechny disciplíny"
      refute html =~ "Všechna období"
    end

    test "prev/next pagination walks the whole catalog", %{conn: conn} do
      organizer = UiFixtures.organizer()
      _a = UiFixtures.published(organizer, %{name: "Stránkovaná A"})
      _b = UiFixtures.published(organizer, %{name: "Stránkovaná B"})
      _c = UiFixtures.published(organizer, %{name: "Stránkovaná C"})

      {:ok, view, html} = live(conn, ~p"/?page_size=2")
      assert html =~ "Stránkovaná A"
      assert html =~ "Stránkovaná B"
      refute html =~ "Stránkovaná C"

      html = render_patch(view, "/?page_size=2&page=2")
      assert html =~ "Stránkovaná C"
      refute html =~ "Stránkovaná A"
      assert html =~ "Strana 2"
      refute has_element?(view, "a", "Další ›")
    end

    test "honest empty state when nothing matches", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/?status=closed")

      assert html =~ "Žádné soutěže v této kategorii"
    end
  end

  describe "demo actor switcher" do
    test "switching issues a full redirect and applies the selection", %{conn: conn} do
      contestant = UiFixtures.user(name: "Herec A", email: "herec-a@test.cz")

      {:ok, view, _html} = live(conn, ~p"/")

      # the switcher must issue a NORMAL full page redirect (not an in-place
      # patch/navigate), so the browser pipeline persists the session cookie
      result =
        view
        |> element("#actor-switcher-form")
        |> render_change(%{"actor_id" => UiFixtures.actor_id(contestant)})

      assert {:error, {:redirect, %{to: "/?actor_id=" <> _id}}} = result

      {:ok, redirected} = follow_redirect(result, conn)

      # an ORDINARY unparameterized navigation afterwards keeps the actor
      # (cookie persisted by the redirect request): the switcher LABEL — not
      # the dropdown options — shows the selected identity
      {:ok, view2, _html} = live(recycle(redirected), ~p"/")
      assert has_element?(view2, ".actor-switcher-label", "Herec A")
    end

    test "cookie contract: selection survives UNPARAMETERIZED ordinary links", %{conn: conn} do
      organizer = UiFixtures.organizer(name: "Cookie Organizátor", email: "cookie@test.cz")

      # ordinary HTTP render with the selection (what the switch redirect does)
      conn = get(conn, "/?actor_id=#{organizer.id}")
      assert conn.resp_cookies["_cubemeet_key"]

      # then ordinary link navigations WITHOUT any actor query — the exact
      # path V8 found broken; each behaves like a separate browser request
      # reusing the same cookie jar
      {:ok, _view, html} = live(recycle(conn), ~p"/moje-prihlasky")
      assert html =~ "Přihlášky — Cookie Organizátor"

      {:ok, _view, html} = live(recycle(conn), ~p"/organizace")
      assert html =~ "Cookie Organizátor"
      refute html =~ "Správa soutěží je jen pro organizátory"

      {:ok, _view, html} = live(recycle(conn), ~p"/")
      assert html =~ "Cookie Organizátor"
    end

    test "visitor option and unknown ids fall back honestly", %{conn: conn} do
      contestant = UiFixtures.user(name: "Herec B", email: "herec-b@test.cz")

      {:ok, view, _html} = live(conn, ~p"/?actor_id=#{contestant.id}")

      result =
        view
        |> element("#actor-switcher-form")
        |> render_change(%{"actor_id" => "visitor"})

      assert {:error, {:redirect, %{to: "/?actor_id=visitor"}}} = result

      {:ok, redirected} = follow_redirect(result, conn)
      assert redirected.resp_body =~ "Návštěvník"

      # continue on the visitor session (fresh view from the redirected conn)
      {:ok, view, _html} = live(recycle(redirected), ~p"/")

      result =
        view
        |> element("#actor-switcher-form")
        |> render_change(%{"actor_id" => "999999"})

      assert {:error, {:redirect, %{to: "/?actor_id=999999"}}} = result

      {:ok, redirected} = follow_redirect(result, conn)
      assert redirected.resp_body =~ "Vybraný herec už neexistuje"
    end
  end

  defp start_running(organizer) do
    competition = UiFixtures.published(organizer)
    [binding_id] = UiFixtures.binding_ids(competition.id)
    round = UiFixtures.round_for(competition.id, binding_id)
    contestant = UiFixtures.user(name: "Běžec", email: "bezec@test.cz")

    registration = UiFixtures.submit(contestant, competition, [binding_id])
    UiFixtures.approve(organizer, registration.id)
    {:ok, _} = Competitions.start_round(organizer.id, round.id)

    competition
  end
end
