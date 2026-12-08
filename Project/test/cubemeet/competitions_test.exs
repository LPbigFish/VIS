defmodule CubeMeet.CompetitionsTest do
  @moduledoc """
  UC01 (create/update_draft/publish) and UC06 (public catalog) — phase 4:
  ownership/can_organize rules, draft retention on failure, generated final
  rounds, atomic data_version bumps and post-commit events.
  """

  use CubeMeet.DataCase, async: false

  alias CubeMeet.Competitions
  alias CubeMeet.Competitions.{Competition, CompetitionDiscipline, Round}
  alias CubeMeet.Fixtures
  alias CubeMeet.Repo

  setup do
    organizer = Fixtures.organizer()
    competitor = Fixtures.user()

    %{organizer: organizer, competitor: competitor, attrs: Fixtures.valid_competition_attrs()}
  end

  # -- UC01: create_competition ------------------------------------------------

  describe "create_competition/2" do
    test "creates a draft owned by the actor", %{organizer: organizer, attrs: attrs} do
      {:ok, competition} = Competitions.create_competition(organizer, attrs)

      assert competition.status == :draft
      assert competition.organizer_id == organizer.id
      assert competition.data_version == 1
    end

    test "rejects actors without can_organize", %{competitor: competitor, attrs: attrs} do
      assert {:error, :forbidden} = Competitions.create_competition(competitor, attrs)
      assert Repo.aggregate(Competition, :count) == 0
    end

    test "validates capacity and date order", %{organizer: organizer, attrs: attrs} do
      assert {:error, changeset} =
               Competitions.create_competition(organizer, %{attrs | capacity: 0})

      assert %{capacity: [_]} = errors_on(changeset)

      invalid_dates = %{attrs | starts_at: attrs.ends_at, ends_at: attrs.starts_at}
      assert {:error, changeset} = Competitions.create_competition(organizer, invalid_dates)
      assert %{starts_at: [_]} = errors_on(changeset)
    end

    test "attaches offered disciplines", %{organizer: organizer, attrs: attrs} do
      d1 = Fixtures.discipline()
      d2 = Fixtures.discipline(scoring_method: :best_of_three)

      {:ok, competition} =
        Competitions.create_competition(
          organizer,
          Map.put(attrs, :discipline_ids, [d1.id, d2.id])
        )

      bindings =
        Repo.all(from(cd in CompetitionDiscipline, where: cd.competition_id == ^competition.id))

      assert Enum.map(bindings, & &1.discipline_id) |> Enum.sort() == Enum.sort([d1.id, d2.id])
    end

    test "rejects unknown disciplines and persists nothing", %{organizer: organizer, attrs: attrs} do
      assert {:error, changeset} =
               Competitions.create_competition(
                 organizer,
                 Map.put(attrs, :discipline_ids, [987_654])
               )

      assert %{discipline_ids: [_]} = errors_on(changeset)
      assert Repo.aggregate(Competition, :count) == 0
    end
  end

  # -- UC01: update_draft --------------------------------------------------------

  describe "update_draft/3" do
    test "updates draft fields", %{organizer: organizer, attrs: attrs} do
      {:ok, competition} = Competitions.create_competition(organizer, attrs)

      {:ok, updated} =
        Competitions.update_draft(organizer, competition.id, %{name: "Přejmenováno", capacity: 7})

      assert updated.name == "Přejmenováno"
      assert updated.capacity == 7
    end

    test "replaces the discipline selection", %{organizer: organizer, attrs: attrs} do
      d1 = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d1.id]))

      d2 = Fixtures.discipline()

      {:ok, _} = Competitions.update_draft(organizer, competition.id, %{discipline_ids: [d2.id]})

      bindings =
        Repo.all(from(cd in CompetitionDiscipline, where: cd.competition_id == ^competition.id))

      assert Enum.map(bindings, & &1.discipline_id) == [d2.id]
    end

    test "forbids non-owners and non-drafts", %{
      organizer: organizer,
      competitor: competitor,
      attrs: attrs
    } do
      d = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      assert {:error, :forbidden} =
               Competitions.update_draft(competitor, competition.id, %{name: "x"})

      {:ok, published} = Competitions.publish_competition(organizer, competition.id)

      assert {:error, :not_draft} =
               Competitions.update_draft(organizer, published.id, %{name: "y"})
    end

    test "failed update leaves the draft and its disciplines unchanged", %{
      organizer: organizer,
      attrs: attrs
    } do
      d1 = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d1.id]))

      assert {:error, changeset} =
               Competitions.update_draft(organizer, competition.id, %{
                 name: "Zrušený pokus",
                 discipline_ids: [987_654]
               })

      assert %{discipline_ids: [_]} = errors_on(changeset)

      reloaded = Repo.reload!(competition)
      assert reloaded.name == competition.name

      bindings =
        Repo.all(from(cd in CompetitionDiscipline, where: cd.competition_id == ^competition.id))

      assert Enum.map(bindings, & &1.discipline_id) == [d1.id]
    end
  end

  # -- UC01: publish_competition ---------------------------------------------------

  describe "publish_competition/2" do
    test "publishes a complete draft, generating one final round per discipline", %{
      organizer: organizer,
      attrs: attrs
    } do
      d1 = Fixtures.discipline()
      d2 = Fixtures.discipline(scoring_method: :best_of_three)

      {:ok, competition} =
        Competitions.create_competition(
          organizer,
          Map.put(attrs, :discipline_ids, [d1.id, d2.id])
        )

      {:ok, published} = Competitions.publish_competition(organizer, competition.id)

      assert published.status == :published
      assert published.published_at
      assert published.data_version == 2

      rounds = Repo.all(from(r in Round, where: r.competition_id == ^published.id))
      assert length(rounds) == 2

      formats = Enum.sort(Enum.map(rounds, &{&1.format, &1.attempt_count, &1.number}))
      assert formats == [{:average_of_five, 5, 1}, {:best_of_three, 3, 1}]
      assert Enum.all?(rounds, &(&1.status == :scheduled and &1.name == "Finále"))
    end

    test "broadcasts competition_published only after commit", %{
      organizer: organizer,
      attrs: attrs
    } do
      d = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{competition.id}")

      {:ok, published} = Competitions.publish_competition(organizer, competition.id)

      assert_received {:competition_published, %{competition_id: id, data_version: 2}}
      assert id == published.id
    end

    test "forbids non-owners and requires can_organize", %{
      organizer: organizer,
      competitor: competitor,
      attrs: attrs
    } do
      d = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      assert {:error, :forbidden} = Competitions.publish_competition(competitor, competition.id)

      organizer_without_capability = Fixtures.user(can_organize: false)

      assert {:error, :forbidden} =
               Competitions.publish_competition(organizer_without_capability, competition.id)
    end

    test "is one-way: publishing twice fails without further changes", %{
      organizer: organizer,
      attrs: attrs
    } do
      d = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      {:ok, published} = Competitions.publish_competition(organizer, competition.id)

      assert {:error, :not_draft} = Competitions.publish_competition(organizer, published.id)
      assert Repo.reload!(published).data_version == 2
    end

    test "incomplete drafts stay drafts on failure", %{organizer: organizer, attrs: attrs} do
      {:ok, competition} =
        Competitions.create_competition(
          organizer,
          Map.drop(attrs, [:starts_at, :ends_at, :registration_deadline])
        )

      assert {:error, changeset} = Competitions.publish_competition(organizer, competition.id)
      assert %{starts_at: [_], ends_at: [_], registration_deadline: [_]} = errors_on(changeset)

      reloaded = Repo.reload!(competition)
      assert reloaded.status == :draft
      assert reloaded.data_version == 1
      assert Repo.all(from(r in Round, where: r.competition_id == ^competition.id)) == []
    end

    test "drafts without disciplines cannot publish", %{organizer: organizer, attrs: attrs} do
      {:ok, competition} = Competitions.create_competition(organizer, attrs)

      assert {:error, changeset} = Competitions.publish_competition(organizer, competition.id)
      assert %{discipline_ids: [_]} = errors_on(changeset)
      assert Repo.reload!(competition).status == :draft
    end
  end

  # -- UC06: public catalog ---------------------------------------------------------

  describe "list_public_competitions/1 (UC06)" do
    test "lists only public competitions with free capacity", %{
      organizer: organizer,
      attrs: attrs
    } do
      d = Fixtures.discipline()

      {:ok, published} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      {:ok, published} = Competitions.publish_competition(organizer, published.id)

      _draft = Fixtures.competition(organizer)

      other = Fixtures.user()
      registration = Fixtures.registration(published, other, status: :approved)

      {:ok, entries} = Competitions.list_public_competitions()
      assert [%{competition: competition, free_capacity: 3}] = entries
      assert competition.id == published.id
      assert Repo.reload!(registration).status == :approved
    end

    test "filters by public status and rejects draft filters", %{
      organizer: organizer,
      attrs: attrs
    } do
      d = Fixtures.discipline()

      {:ok, published} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      {:ok, published} = Competitions.publish_competition(organizer, published.id)

      _running = Fixtures.competition(organizer, status: :running)

      assert {:ok, entries} = Competitions.list_public_competitions(status: :published)
      assert [%{competition: c}] = entries
      assert c.id == published.id

      assert {:ok, [_]} = Competitions.list_public_competitions(status: :running)
      assert {:error, :invalid_status} = Competitions.list_public_competitions(status: :draft)
    end

    test "paginates with bounded page sizes", %{organizer: organizer, attrs: attrs} do
      d = Fixtures.discipline()

      for _ <- 1..3 do
        {:ok, c} =
          Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

        {:ok, _} = Competitions.publish_competition(organizer, c.id)
      end

      assert {:ok, entries} = Competitions.list_public_competitions(page: 1, page_size: 2)
      assert length(entries) == 2
      assert {:ok, entries} = Competitions.list_public_competitions(page: 2, page_size: 2)
      assert length(entries) == 1
      assert {:ok, entries} = Competitions.list_public_competitions(page_size: 500)
      assert length(entries) == 3
    end
  end

  describe "get_public_competition/1 (UC06)" do
    test "returns detail with disciplines and free capacity", %{
      organizer: organizer,
      attrs: attrs
    } do
      d = Fixtures.discipline(name: "3×3×3 Cube")

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      {:ok, competition} = Competitions.publish_competition(organizer, competition.id)
      Fixtures.registration(competition, Fixtures.user(), status: :approved)

      assert {:ok, %{competition: c, disciplines: [binding], free_capacity: 3}} =
               Competitions.get_public_competition(competition.id)

      assert c.id == competition.id
      assert binding.discipline.name == "3×3×3 Cube"
    end

    test "drafts do not exist publicly", %{organizer: organizer, attrs: attrs} do
      {:ok, competition} = Competitions.create_competition(organizer, attrs)

      assert {:error, :not_found} = Competitions.get_public_competition(competition.id)
      assert {:error, :not_found} = Competitions.get_public_competition(987_654)
    end
  end

  describe "list_own_drafts/1" do
    test "returns only the organizer's own drafts", %{
      organizer: organizer,
      competitor: competitor,
      attrs: attrs
    } do
      {:ok, draft} = Competitions.create_competition(organizer, attrs)
      other = Fixtures.organizer()
      {:ok, _other_draft} = Competitions.create_competition(other, attrs)

      assert {:ok, [%Competition{id: id}]} = Competitions.list_own_drafts(organizer)
      assert id == draft.id
      assert {:ok, []} = Competitions.list_own_drafts(competitor)
    end
  end

  # -- T3C: canonical demo actors (AM3) -------------------------------------------

  describe "canonical demo actors (AM3)" do
    test "capabilities come from the stored row, never the submitted struct", %{
      organizer: organizer,
      competitor: competitor,
      attrs: attrs
    } do
      # Stored non-organizer forging can_organize: true stays forbidden.
      assert {:error, :forbidden} =
               Competitions.create_competition(%{competitor | can_organize: true}, attrs)

      # Stored organizer forging can_organize: false still acts with the
      # stored capability.
      d = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(
          %{organizer | can_organize: false},
          Map.put(attrs, :discipline_ids, [d.id])
        )

      assert {:ok, _published} =
               Competitions.publish_competition(
                 %{organizer | can_organize: false},
                 competition.id
               )
    end

    test "switching to any existing id is intentional selection, not a forgery", %{
      organizer: organizer,
      competitor: competitor,
      attrs: attrs
    } do
      d = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      # Selecting the organizer's id (any caller fields) acts as the organizer.
      assert {:ok, _} =
               Competitions.publish_competition(
                 %{competitor | id: organizer.id, can_organize: false, email: "intruder@test.cz"},
                 competition.id
               )

      # Selecting a non-organizer's id (forged capability) stays forbidden.
      {:ok, other_draft} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      assert {:error, :forbidden} =
               Competitions.publish_competition(
                 %{organizer | id: competitor.id, can_organize: true},
                 other_draft.id
               )
    end

    test "unknown, deleted and malformed selections are bounded errors", %{
      competitor: competitor,
      attrs: attrs
    } do
      assert {:error, :not_found} = Competitions.create_competition(987_654, attrs)

      ghost = Fixtures.user()
      Repo.delete!(ghost)
      assert {:error, :not_found} = Competitions.create_competition(ghost, attrs)

      assert {:error, :invalid_actor} = Competitions.create_competition(nil, attrs)
      assert {:error, :invalid_actor} = Competitions.create_competition("5", attrs)

      assert {:error, :invalid_actor} =
               Competitions.create_competition(%CubeMeet.Accounts.User{}, attrs)

      assert {:error, :not_found} = Competitions.list_own_drafts(987_654)
    end
  end

  # -- T3C: draft edit versioning ---------------------------------------------------

  describe "update_draft versioning" do
    test "successful edits increment data_version exactly once and return it", %{
      organizer: organizer,
      attrs: attrs
    } do
      d = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d.id]))

      {:ok, edited} =
        Competitions.update_draft(organizer, competition.id, %{name: "Jméno v2", capacity: 9})

      assert edited.data_version == 2
      assert Repo.reload!(competition).data_version == 2

      {:ok, edited} = Competitions.update_draft(organizer, competition.id, %{capacity: 10})
      assert edited.data_version == 3
      assert Repo.reload!(competition).data_version == 3
    end

    test "discipline reselection increments as well", %{organizer: organizer, attrs: attrs} do
      d1 = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d1.id]))

      d2 = Fixtures.discipline()

      {:ok, edited} =
        Competitions.update_draft(organizer, competition.id, %{discipline_ids: [d2.id]})

      assert edited.data_version == 2

      bindings =
        Repo.all(from(cd in CompetitionDiscipline, where: cd.competition_id == ^competition.id))

      assert Enum.map(bindings, & &1.discipline_id) == [d2.id]
    end

    test "failed edits leave fields, bindings and version unchanged", %{
      organizer: organizer,
      attrs: attrs
    } do
      d1 = Fixtures.discipline()

      {:ok, competition} =
        Competitions.create_competition(organizer, Map.put(attrs, :discipline_ids, [d1.id]))

      assert {:error, changeset} =
               Competitions.update_draft(organizer, competition.id, %{
                 name: "Nikdy neuloženo",
                 discipline_ids: [987_654]
               })

      assert %{discipline_ids: [_]} = errors_on(changeset)

      reloaded = Repo.reload!(competition)
      assert reloaded.name == competition.name
      assert reloaded.data_version == 1

      bindings =
        Repo.all(from(cd in CompetitionDiscipline, where: cd.competition_id == ^competition.id))

      assert Enum.map(bindings, & &1.discipline_id) == [d1.id]
    end
  end
end
