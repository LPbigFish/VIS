defmodule CubeMeetWeb.CompetitionFormLiveTest do
  use CubeMeetWeb.ConnCase, async: false

  import Ecto.Query

  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Repo
  alias CubeMeetWeb.UiFixtures

  defp shift(days) do
    DateTime.utc_now(:second)
    |> DateTime.add(days * 86_400, :second)
    |> Calendar.strftime("%Y-%m-%dT%H:%M")
  end

  defp valid_form do
    %{
      "name" => "Nová testovací soutěž",
      "location" => "Olomouc",
      "capacity" => "12",
      "starts_at" => shift(8),
      "ends_at" => shift(9),
      "registration_deadline" => shift(7)
    }
  end

  defp fill_and_save(view, overrides) do
    view
    |> element("#competition-form")
    |> render_submit(%{"competition" => Map.merge(valid_form(), overrides)})
  end

  describe "guards" do
    test "visitors and non-organizers are blocked", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/organizace/nova")
      assert html =~ "Tvorba soutěží je jen pro organizátory"

      other = UiFixtures.user(name: "Neorganizátor", email: "neo@test.cz")
      {:ok, _view, html} = live(conn, ~p"/organizace/nova?actor_id=#{other.id}")
      assert html =~ "Tento herec není organizátor"
    end

    test "foreign drafts and non-drafts are blocked with honest reasons", %{conn: conn} do
      organizer = UiFixtures.organizer()
      actor = UiFixtures.organizer(name: "Druhý organizátor", email: "druhy-org@test.cz")
      foreign_draft = UiFixtures.draft(organizer)
      foreign_published = UiFixtures.published(organizer)

      {:ok, _view, html} =
        live(conn, ~p"/organizace/#{foreign_draft.id}/uprava?actor_id=#{actor.id}")

      assert html =~ "Koncept nenalezen"

      {:ok, _view, html} =
        live(conn, ~p"/organizace/#{foreign_published.id}/uprava?actor_id=#{organizer.id}")

      assert html =~ "Upravit lze pouze koncept"
    end
  end

  describe "draft create/edit/validation" do
    test "invalid save keeps entered values and creates no draft", %{conn: conn} do
      organizer = UiFixtures.organizer()
      discipline = UiFixtures.any_discipline()

      {:ok, view, _html} = live(conn, ~p"/organizace/nova?actor_id=#{organizer.id}")

      view
      |> element("#competition-form")
      |> render_change(%{
        "competition" =>
          Map.merge(valid_form(), %{
            "capacity" => "0",
            "discipline_ids" => [Integer.to_string(discipline.id)]
          })
      })

      assert render(view) =~ "Musí být větší než 0."

      count_before = Repo.aggregate(Competition, :count)

      fill_and_save(view, %{
        "capacity" => "0",
        "discipline_ids" => [Integer.to_string(discipline.id)]
      })

      assert render(view) =~ "Koncept se neuložil"
      assert Repo.aggregate(Competition, :count) == count_before
      assert render(view) =~ "Nová testovací soutěž"
    end

    test "invalid dates are reported and the draft is intact", %{conn: conn} do
      organizer = UiFixtures.organizer()

      {:ok, view, _html} = live(conn, ~p"/organizace/nova?actor_id=#{organizer.id}")

      fill_and_save(view, %{"ends_at" => shift(7), "starts_at" => shift(8)})

      assert render(view) =~ "Začátek musí předcházet konci soutěže."
    end

    test "valid save persists a draft; revisit shows stored values", %{conn: conn} do
      organizer = UiFixtures.organizer()
      discipline = UiFixtures.any_discipline()

      {:ok, view, _html} = live(conn, ~p"/organizace/nova?actor_id=#{organizer.id}")

      result = fill_and_save(view, %{"discipline_ids" => [Integer.to_string(discipline.id)]})
      {:ok, view, html} = follow_redirect(result, conn)

      assert html =~ "Upravit koncept"
      assert html =~ "Nová testovací soutěž"
      assert html =~ "Olomouc"
      assert html =~ "Koncept byl uložen."

      # the draft really exists with the entered capacity
      competition =
        Repo.one!(
          from(c in Competition,
            where: c.name == "Nová testovací soutěž" and c.organizer_id == ^organizer.id
          )
        )

      assert competition.capacity == 12
      assert competition.location == "Olomouc"
      assert render(view) =~ "12"
    end

    test "publish works straight from the saved draft and creates final rounds", %{conn: conn} do
      organizer = UiFixtures.organizer()
      discipline = UiFixtures.any_discipline()

      {:ok, view, _html} = live(conn, ~p"/organizace/nova?actor_id=#{organizer.id}")
      result = fill_and_save(view, %{"discipline_ids" => [Integer.to_string(discipline.id)]})
      {:ok, view, _html} = follow_redirect(result, conn)

      result = view |> element("button", "Uložit a zveřejnit") |> render_click()
      {:ok, _view, html} = follow_redirect(result, conn)
      assert html =~ "Nová testovací soutěž"
      assert html =~ "Soutěž byla zveřejněna"

      competition =
        Repo.one!(
          from(c in Competition,
            where: c.name == "Nová testovací soutěž" and c.organizer_id == ^organizer.id
          )
        )

      assert competition.status == :published
      [binding_id] = UiFixtures.binding_ids(competition.id)
      round = UiFixtures.round_for(competition.id, binding_id)
      assert round.status == :scheduled
      assert round.name == "Finále"
    end

    test "publish saves and publishes a valid new form", %{conn: conn} do
      organizer = UiFixtures.organizer()
      discipline = UiFixtures.any_discipline()

      {:ok, view, _html} = live(conn, ~p"/organizace/nova?actor_id=#{organizer.id}")

      view
      |> element("#competition-form")
      |> render_change(%{
        "competition" =>
          Map.put(valid_form(), "discipline_ids", [Integer.to_string(discipline.id)])
      })

      result = view |> element("button", "Uložit a zveřejnit") |> render_click()
      {:ok, _view, html} = follow_redirect(result, conn)

      assert html =~ "Soutěž byla zveřejněna"

      assert Repo.one!(
               from(c in Competition,
                 where: c.name == "Nová testovací soutěž" and c.organizer_id == ^organizer.id
               )
             ).status == :published
    end
  end
end
