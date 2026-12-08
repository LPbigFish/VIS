defmodule CubeMeetWeb.OrganizerManageLiveTest do
  use CubeMeetWeb.ConnCase, async: false

  import Ecto.Query

  alias CubeMeet.Competitions
  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Registrations
  alias CubeMeet.Repo
  alias CubeMeetWeb.UiFixtures

  defp manage_path(competition, actor),
    do: ~p"/organizace/#{competition.id}/sprava?actor_id=#{actor.id}"

  defp registration_id(competition, user) do
    Repo.one!(
      from(r in Registrations.Registration,
        where: r.competition_id == ^competition.id and r.user_id == ^user.id,
        select: r.id
      )
    )
  end

  describe "guards" do
    test "visitors and non-owners are blocked", %{conn: conn} do
      organizer = UiFixtures.organizer()
      actor = UiFixtures.organizer(name: "Cizí organizátor", email: "cizi@test.cz")
      competition = UiFixtures.published(organizer)

      {:ok, _view, html} = live(conn, ~p"/organizace/#{competition.id}/sprava")
      assert html =~ "Správa není dostupná"

      {:ok, _view, html} = live(conn, manage_path(competition, actor))
      assert html =~ "Správa není dostupná"
    end

    test "forged export on a blocked page is refused without creating a file", %{conn: conn} do
      organizer = UiFixtures.organizer()
      outsider = UiFixtures.organizer(name: "Cizí export", email: "cizi-export@test.cz")

      %{competition: competition} =
        UiFixtures.closed_round(organizer, UiFixtures.user(), [UiFixtures.user()])

      dir = Path.join("/tmp/opencode", "s2c-export-#{System.unique_integer([:positive])}")
      Application.put_env(:cubemeet, :export_dir, dir)

      on_exit(fn ->
        Application.delete_env(:cubemeet, :export_dir)
        File.rm_rf(dir)
      end)

      {:ok, view, html} = live(conn, manage_path(competition, outsider))
      assert html =~ "Správa není dostupná"

      assert render_click(view, "export-results", %{}) =~ "Správa není dostupná"
      refute File.exists?(Path.join(dir, "competition-#{competition.id}.json"))

      assert Repo.get!(Competitions.Competition, competition.id).data_version ==
               competition.data_version
    end

    test "forged event ids of foreign registrations are rejected by the context", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      foreign = UiFixtures.published(UiFixtures.organizer())
      [binding_id] = UiFixtures.binding_ids(foreign.id)
      outsider = UiFixtures.user()
      UiFixtures.submit(outsider, foreign, [binding_id])

      {:ok, view, _html} = live(conn, manage_path(competition, organizer))

      html = render_click(view, "approve", %{"id" => registration_id(foreign, outsider)})

      assert html =~ "Nemáte oprávnění"
    end
  end

  describe "registration decisions (UC03)" do
    test "approve flips persisted status and decrements public capacity", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      contestant = UiFixtures.user(name: "Schválený", email: "schvaleny@test.cz")

      registration = UiFixtures.submit(contestant, competition, [binding_id])

      {:ok, view, _html} = live(conn, manage_path(competition, organizer))

      view |> element("button", "Schválit") |> render_click()

      assert render(view) =~ "Přihláška byla schválena."
      assert Repo.get!(Registrations.Registration, registration.id).status == :approved
      {:ok, _view, html} = live(conn, ~p"/souteze/#{competition.id}")
      assert html =~ "3 volných z 4 míst"
    end

    test "reject requires a mandatory reason", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      contestant = UiFixtures.user()

      UiFixtures.submit(contestant, competition, [binding_id])

      {:ok, view, _html} = live(conn, manage_path(competition, organizer))

      view |> element("button", "Zamítnout…") |> render_click()

      html =
        view |> element("form[phx-submit='confirm-reject']") |> render_submit(%{"reason" => ""})

      assert html =~ "Důvod zamítnutí je povinný."
    end

    test "reject with reason persists rejected + reason", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      contestant = UiFixtures.user()

      registration = UiFixtures.submit(contestant, competition, [binding_id])

      {:ok, view, _html} = live(conn, manage_path(competition, organizer))

      view |> element("button", "Zamítnout…") |> render_click()

      view
      |> element("form[phx-submit='confirm-reject']")
      |> render_submit(%{"reason" => "Nedostatečná kvalifikace"})

      assert render(view) =~ "Přihláška byla zamítnuta."
      assert render(view) =~ "Nedostatečná kvalifikace"

      reloaded = Repo.get!(Registrations.Registration, registration.id)
      assert reloaded.status == :rejected
      assert reloaded.rejection_reason == "Nedostatečná kvalifikace"
    end

    test "approving into full capacity persists the automatic rejection", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer, %{capacity: 1})
      [binding_id] = UiFixtures.binding_ids(competition.id)

      first = UiFixtures.user(name: "První", email: "prvni@test.cz")
      first_reg = UiFixtures.submit(first, competition, [binding_id])

      second = UiFixtures.user(name: "Druhý", email: "druhy@test.cz")
      second_reg = UiFixtures.submit(second, competition, [binding_id])

      # capacity fills up between the two submissions
      UiFixtures.approve(organizer, first_reg.id)

      {:ok, view, _html} = live(conn, manage_path(competition, organizer))

      view |> element("button", "Schválit") |> render_click()

      assert render(view) =~ "Kapacita je naplněná"

      reloaded = Repo.get!(Registrations.Registration, second_reg.id)
      assert reloaded.status == :rejected
      assert reloaded.rejection_reason
    end
  end

  describe "round lifecycle and recorders (UC08/UC09)" do
    setup do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      round = UiFixtures.round_for(competition.id, binding_id)

      %{
        organizer: organizer,
        competition: competition,
        binding_id: binding_id,
        round: round
      }
    end

    test "start is blocked while pending registrations exist", ctx do
      contestant = UiFixtures.user()
      UiFixtures.submit(contestant, ctx.competition, [ctx.binding_id])

      {:ok, view, _html} = live(Map.get(ctx, :conn), manage_path(ctx.competition, ctx.organizer))

      view |> element("button", "Zahájit kolo") |> render_click()

      assert render(view) =~ "Nejprve rozhodněte o čekajících přihláškách."
    end

    test "assign + revoke recorder, then start", ctx do
      recorder = UiFixtures.user(name: "Zapisovatel", email: "zapisovatel@test.cz")

      {:ok, view, _html} = live(Map.get(ctx, :conn), manage_path(ctx.competition, ctx.organizer))

      view
      |> element("form[phx-submit='assign-recorder']")
      |> render_submit(%{"user_id" => Integer.to_string(recorder.id)})

      assert render(view) =~ "Zapisovatel byl přidělen."
      assert render(view) =~ "Zapisovatel"

      view |> element("button", "Odvolat Zapisovatel") |> render_click()
      assert render(view) =~ "Zapisovatel byl odvolán."

      {:ok, assignment} =
        Competitions.assign_recorder(ctx.organizer.id, ctx.round.id, recorder.id)

      assert assignment.is_active

      view |> element("button", "Zahájit kolo") |> render_click()
      assert render(view) =~ "Kolo bylo zahájeno"
    end

    test "close with incomplete attempts fails; close with complete succeeds; reopen works",
         ctx do
      recorder = UiFixtures.user(name: "Zapisovatel", email: "zapisovatel@test.cz")
      contestant = UiFixtures.user(name: "Soutěžící", email: "soutezici@test.cz")

      registration = UiFixtures.submit(contestant, ctx.competition, [ctx.binding_id])
      UiFixtures.approve(ctx.organizer, registration.id)
      {:ok, _} = Competitions.assign_recorder(ctx.organizer.id, ctx.round.id, recorder.id)
      {:ok, _} = Competitions.start_round(ctx.organizer.id, ctx.round.id)

      {:ok, view, _html} = live(Map.get(ctx, :conn), manage_path(ctx.competition, ctx.organizer))

      view |> element("button", "Uzavřít kolo") |> render_click()
      assert render(view) =~ "Kolo nemá kompletní výsledky."

      UiFixtures.record_all(recorder, ctx.round.id, contestant.id)
      Events.broadcast(Events.competition_topic(ctx.competition.id), :results_updated, %{})

      view |> element("button", "Uzavřít kolo") |> render_click()
      assert render(view) =~ "Kolo bylo uzavřeno."

      view |> element("button", "Znovu otevřít") |> render_click()
      assert render(view) =~ "Kolo bylo znovu otevřeno."
    end
  end

  describe "publication (UC05)" do
    test "incomplete preview blocks confirmation without silent finalization", %{conn: conn} do
      organizer = UiFixtures.organizer()
      recorder = UiFixtures.user()
      contestant = UiFixtures.user()

      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      round = UiFixtures.round_for(competition.id, binding_id)

      registration = UiFixtures.submit(contestant, competition, [binding_id])
      UiFixtures.approve(organizer, registration.id)
      {:ok, _} = Competitions.assign_recorder(organizer.id, round.id, recorder.id)
      {:ok, _} = Competitions.start_round(organizer.id, round.id)
      UiFixtures.record_all(recorder, round.id, contestant.id, 500)
      # round stays ACTIVE — publication must stay incomplete

      {:ok, view, _html} = live(conn, manage_path(competition, organizer))

      assert render(view) =~ "Zveřejnění zatím není možné"
      assert render(view) =~ "Neuzavřená kola"

      # the actual preview table shows the recorded result (rank + status)
      assert render(view) =~ "Náhled výsledků k potvrzené verzi"
      assert render(view) =~ "Hotovo"
      assert render(view) =~ "#1"

      # incomplete: confirm cannot happen (no confirm button is offered)
      refute has_element?(view, "button", "Potvrdit zveřejnění")
      assert Repo.get!(Competitions.Competition, competition.id).status == :running
    end

    test "ready preview confirms finalization; the competition closes and results go final", %{
      conn: conn
    } do
      organizer = UiFixtures.organizer()
      recorder = UiFixtures.user()
      contestant = UiFixtures.user(name: "Kompletní", email: "kompletni@test.cz")

      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      round = UiFixtures.round_for(competition.id, binding_id)

      registration = UiFixtures.submit(contestant, competition, [binding_id])
      UiFixtures.approve(organizer, registration.id)
      {:ok, _} = Competitions.assign_recorder(organizer.id, round.id, recorder.id)
      {:ok, _} = Competitions.start_round(organizer.id, round.id)
      UiFixtures.record_all(recorder, round.id, contestant.id)
      {:ok, _} = Competitions.close_round(organizer.id, round.id)

      {:ok, view, _html} = live(conn, manage_path(competition, organizer))
      assert render(view) =~ "Soutěž je připravena ke zveřejnění."
      assert render(view) =~ "Kompletní"
      assert render(view) =~ "Náhled výsledků k potvrzené verzi"

      view |> element("button", "Zveřejnit finální výsledky…") |> render_click()
      assert has_element?(view, "button", "Potvrdit zveřejnění")

      view |> element("button", "Potvrdit zveřejnění") |> render_click()

      assert render(view) =~ "soutěž je uzavřená"
      assert Repo.get!(Competitions.Competition, competition.id).status == :closed
      {:ok, _view, html} = live(conn, ~p"/souteze/#{competition.id}")
      assert html =~ "Finální výsledky"
    end

    test "stale preview version is rejected visibly and the preview refreshes", %{conn: conn} do
      organizer = UiFixtures.organizer()
      recorder = UiFixtures.user()
      contestant = UiFixtures.user(name: "Stálý", email: "staly@test.cz")

      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      round = UiFixtures.round_for(competition.id, binding_id)

      registration = UiFixtures.submit(contestant, competition, [binding_id])
      UiFixtures.approve(organizer, registration.id)
      {:ok, _} = Competitions.assign_recorder(organizer.id, round.id, recorder.id)
      {:ok, _} = Competitions.start_round(organizer.id, round.id)
      UiFixtures.record_all(recorder, round.id, contestant.id)
      {:ok, _} = Competitions.close_round(organizer.id, round.id)

      {:ok, view, _html} = live(conn, manage_path(competition, organizer))

      # data changes AFTER the preview was loaded (no broadcast → no reload)
      Competitions.bump_data_version(competition.id)

      view |> element("button", "Zveřejnit finální výsledky…") |> render_click()
      view |> element("button", "Potvrdit zveřejnění") |> render_click()

      assert render(view) =~ "Data se mezitím změnila"
      assert Repo.get!(Competitions.Competition, competition.id).status != :closed

      # the preview was reloaded with the fresh version and confirm now works
      view |> element("button", "Zveřejnit finální výsledky…") |> render_click()
      view |> element("button", "Potvrdit zveřejnění") |> render_click()
      assert render(view) =~ "soutěž je uzavřená"
    end

    test "closed competition is read-only with explicit export button, link and retryable storage error",
         %{conn: conn} do
      organizer = UiFixtures.organizer()
      recorder = UiFixtures.user()
      contestant = UiFixtures.user(name: "Uzavřený", email: "uzavreny@test.cz")

      %{competition: competition} = UiFixtures.closed_round(organizer, recorder, [contestant])

      # isolated export dir under /tmp/opencode (never the project tree)
      dir = Path.join("/tmp/opencode", "s2-manage-#{System.unique_integer([:positive])}")
      Application.put_env(:cubemeet, :export_dir, dir)

      on_exit(fn ->
        Application.delete_env(:cubemeet, :export_dir)
        File.rm_rf(dir)
      end)

      {:ok, view, html} = live(conn, manage_path(competition, organizer))

      # read-only competition, but the explicit export button is offered
      assert html =~ "nelze je měnit"
      assert html =~ "Exportovat výsledky"
      refute has_element?(view, "button", "Schválit")
      refute has_element?(view, "button", "Zahájit kolo")
      refute has_element?(view, "button", "Zveřejnit finální výsledky…")

      # no saved export yet: no download link, honest copy
      refute has_element?(view, "a", "Stáhnout uložený export")
      assert render(view) =~ "Uložený export zatím neexistuje"

      # storage failure is a visible retryable error and creates no link
      blocker = Path.join(dir, "blocker")
      File.mkdir_p!(dir)
      File.write!(blocker, "not a directory")
      Application.put_env(:cubemeet, :export_dir, Path.join(blocker, "sub"))

      html = render_click(view, "export-results", %{})
      assert html =~ "Uložení exportu selhalo"
      refute has_element?(view, "a", "Stáhnout uložený export")

      # retry after the storage problem is fixed succeeds and exposes the link
      Application.put_env(:cubemeet, :export_dir, Path.dirname(blocker))
      html = render_click(view, "export-results", %{})
      assert html =~ "Export byl uložen jako competition-#{competition.id}"
      assert has_element?(view, "a", "Stáhnout uložený export")

      # a revisit finds the existing file without generating anything
      {:ok, _view, html} = live(conn, manage_path(competition, organizer))
      assert html =~ "Stáhnout uložený export"
    end
  end

  describe "live refresh" do
    test "competition events refresh owner data", %{conn: conn} do
      organizer = UiFixtures.organizer()
      competition = UiFixtures.published(organizer)
      [binding_id] = UiFixtures.binding_ids(competition.id)
      contestant = UiFixtures.user(name: "Živá přihláška", email: "ziva@test.cz")

      {:ok, view, _html} = live(conn, manage_path(competition, organizer))
      assert render(view) =~ "Přihlášky (0)"

      UiFixtures.submit(contestant, competition, [binding_id])
      Events.broadcast(Events.competition_topic(competition.id), :registration_submitted, %{})

      assert render(view) =~ "Přihlášky (1)"
    end
  end
end
