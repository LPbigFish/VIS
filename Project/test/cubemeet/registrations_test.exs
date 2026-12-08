defmodule CubeMeet.RegistrationsTest do
  @moduledoc """
  UC02 (submit), UC03 (approve/reject) and UC07 (cancel) — phase 5: atomic
  pending + participations, window/duplicate/capacity rules, pending-only
  owner decisions, full-capacity rejection with persisted reason,
  cancellation freeing capacity, version bumps and post-commit events.
  """

  use CubeMeet.DataCase, async: false

  alias CubeMeet.{Competitions, Fixtures, Registrations}
  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}
  alias CubeMeet.Repo

  setup do
    organizer = Fixtures.organizer()
    competitor = Fixtures.user()

    %{organizer: organizer, competitor: competitor, other: Fixtures.user()}
  end

  defp published_competition(organizer, overrides \\ []) do
    d1 = Fixtures.discipline()
    d2 = Fixtures.discipline()

    attrs =
      Fixtures.valid_competition_attrs()
      |> Map.merge(Map.new(overrides))
      |> Map.put(:discipline_ids, [d1.id, d2.id])

    {:ok, competition} = Competitions.create_competition(organizer, attrs)
    {:ok, competition} = Competitions.publish_competition(organizer, competition.id)

    ids =
      CubeMeet.Competitions.CompetitionQuery.offered(competition.id)
      |> Repo.all()
      |> Enum.map(& &1.id)

    %{competition: competition, offered_ids: ids}
  end

  defp subscribe(registration) do
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{registration.competition_id}")
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "user:#{registration.user_id}")
  end

  # -- pure transitions --------------------------------------------------------

  describe "pure state transitions" do
    test "decision changesets are pending-only" do
      approved = %Registration{status: :approved}
      now = DateTime.utc_now(:second)

      assert %{status: [_]} =
               errors_on(Registration.approve_changeset(approved, now))

      assert %{status: [_]} = errors_on(Registration.reject_changeset(approved, "reason", now))
    end

    test "rejection reason may not be blank" do
      pending = %Registration{status: :pending}

      assert %{rejection_reason: [_]} =
               errors_on(Registration.reject_changeset(pending, "   ", DateTime.utc_now(:second)))
    end

    test "registration_open? follows status and deadline" do
      now = DateTime.utc_now(:second)
      open = %Competition{status: :published, registration_deadline: DateTime.add(now, 60)}
      at_boundary = %Competition{status: :published, registration_deadline: now}
      past = %Competition{status: :published, registration_deadline: DateTime.add(now, -60)}
      draft = %Competition{status: :draft, registration_deadline: DateTime.add(now, 60)}

      assert Competition.registration_open?(open, now)
      assert Competition.registration_open?(at_boundary, now)
      refute Competition.registration_open?(past, now)
      refute Competition.registration_open?(draft, now)
    end
  end

  # -- UC02 -----------------------------------------------------------------------

  describe "submit_registration/3 (UC02)" do
    test "atomically creates pending registration and participations", %{
      organizer: organizer,
      competitor: competitor
    } do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)

      Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{competition.id}")
      Phoenix.PubSub.subscribe(CubeMeet.PubSub, "user:#{competitor.id}")

      assert {:ok, registration} =
               Registrations.submit_registration(competitor, competition.id, ids)

      assert registration.status == :pending
      assert registration.competition_id == competition.id
      assert registration.submitted_at

      participations =
        Repo.all(from(p in DisciplineParticipation, where: p.registration_id == ^registration.id))

      assert Enum.map(participations, & &1.competition_discipline_id) |> Enum.sort() ==
               Enum.sort(ids)

      assert Enum.all?(participations, &(&1.competition_id == competition.id))
      assert Repo.reload!(competition).data_version == 3

      data = %{
        competition_id: competition.id,
        registration_id: registration.id,
        user_id: competitor.id,
        status: :pending,
        data_version: 3
      }

      assert_received {:registration_submitted, ^data}
      assert_received {:registration_submitted, ^data}
    end

    test "rejects duplicates of any prior status", %{organizer: organizer, competitor: competitor} do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)
      {:ok, _} = Registrations.submit_registration(competitor, competition.id, ids)

      assert {:error, :duplicate_registration} =
               Registrations.submit_registration(competitor, competition.id, ids)

      rejected_user = Fixtures.user()

      _rejected =
        Fixtures.registration(competition, rejected_user,
          status: :rejected,
          rejection_reason: "x"
        )

      assert {:error, :duplicate_registration} =
               Registrations.submit_registration(rejected_user, competition.id, ids)

      cancelled_user = Fixtures.user()
      _cancelled = Fixtures.registration(competition, cancelled_user, status: :cancelled)

      assert {:error, :duplicate_registration} =
               Registrations.submit_registration(cancelled_user, competition.id, ids)
    end

    test "rejects submissions outside the registration window", %{
      organizer: organizer,
      competitor: competitor
    } do
      %{competition: competition, offered_ids: ids} =
        published_competition(organizer,
          registration_deadline: DateTime.add(DateTime.utc_now(:second), -3600, :second)
        )

      assert {:error, :registration_closed} =
               Registrations.submit_registration(competitor, competition.id, ids)
    end

    test "drafts do not exist publicly", %{organizer: organizer, competitor: competitor} do
      {:ok, draft} =
        Competitions.create_competition(organizer, Fixtures.valid_competition_attrs())

      assert {:error, :not_found} =
               Registrations.submit_registration(competitor, draft.id, [1])
    end

    test "rejects empty, malformed and foreign selections without persisting", %{
      competitor: competitor
    } do
      %{competition: competition, offered_ids: ids} = published_competition(Fixtures.organizer())
      %{competition: other} = published_competition(Fixtures.organizer())

      other_ids =
        CubeMeet.Competitions.CompetitionQuery.offered(other.id)
        |> Repo.all()
        |> Enum.map(& &1.id)

      assert {:error, :invalid_disciplines} =
               Registrations.submit_registration(competitor, competition.id, [])

      assert {:error, :invalid_disciplines} =
               Registrations.submit_registration(competitor, competition.id, "3x3")

      assert {:error, :invalid_disciplines} =
               Registrations.submit_registration(competitor, competition.id, [987_654])

      assert {:error, :invalid_disciplines} =
               Registrations.submit_registration(competitor, competition.id, other_ids)

      assert {:error, :invalid_disciplines} =
               Registrations.submit_registration(competitor, competition.id, ids ++ [987_654])

      assert Repo.aggregate(Registration, :count) == 0
    end

    test "rejects submissions when capacity is full", %{organizer: organizer, other: other} do
      %{competition: competition, offered_ids: ids} =
        published_competition(organizer, capacity: 1)

      first = Fixtures.user()
      {:ok, _} = Registrations.submit_registration(first, competition.id, ids)

      {:ok, _} =
        Registrations.approve_registration(
          organizer,
          Repo.get_by!(Registration, competition_id: competition.id, user_id: first.id).id
        )

      assert {:error, :competition_full} =
               Registrations.submit_registration(other, competition.id, ids)
    end
  end

  # -- UC03 ------------------------------------------------------------------------

  describe "approve_registration/2 (UC03)" do
    test "approves a pending registration with decision time, version bump and event", %{
      organizer: organizer,
      competitor: competitor
    } do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)
      {:ok, registration} = Registrations.submit_registration(competitor, competition.id, ids)
      subscribe(registration)

      assert {:ok, approved} = Registrations.approve_registration(organizer, registration.id)
      assert approved.status == :approved
      assert approved.decided_at
      assert Repo.reload!(competition).data_version == 4

      assert_received {:registration_decided,
                       %{status: :approved, registration_id: id, data_version: 4}}

      assert id == approved.id
      assert_received {:registration_decided, %{status: :approved}}
    end

    test "persists a rejected decision with reason when capacity is full", %{
      organizer: organizer,
      competitor: competitor,
      other: other
    } do
      %{competition: competition, offered_ids: ids} =
        published_competition(organizer, capacity: 1)

      {:ok, first} = Registrations.submit_registration(competitor, competition.id, ids)
      {:ok, second} = Registrations.submit_registration(other, competition.id, ids)

      {:ok, _} = Registrations.approve_registration(organizer, first.id)
      subscribe(second)

      assert {:ok, rejected} = Registrations.approve_registration(organizer, second.id)
      assert rejected.status == :rejected
      assert rejected.rejection_reason =~ "Kapacita"
      assert rejected.decided_at

      assert_received {:registration_decided, %{status: :rejected, user_id: user_id}}
      assert user_id == other.id

      assert Repo.aggregate(
               from(r in Registration, where: r.status == :approved),
               :count
             ) == 1
    end

    test "owner-only and pending-only", %{organizer: organizer, competitor: competitor} do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)
      {:ok, registration} = Registrations.submit_registration(competitor, competition.id, ids)

      assert {:error, :forbidden} =
               Registrations.approve_registration(competitor, registration.id)

      {:ok, _} = Registrations.approve_registration(organizer, registration.id)
      assert {:error, changeset} = Registrations.approve_registration(organizer, registration.id)
      assert %{status: [_]} = errors_on(changeset)
    end
  end

  describe "reject_registration/3 (UC03)" do
    test "persists reason and decision time", %{organizer: organizer, competitor: competitor} do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)
      {:ok, registration} = Registrations.submit_registration(competitor, competition.id, ids)
      subscribe(registration)

      assert {:ok, rejected} =
               Registrations.reject_registration(organizer, registration.id, "Kapacita obsazena")

      assert rejected.status == :rejected
      assert rejected.rejection_reason == "Kapacita obsazena"
      assert rejected.decided_at
      assert Repo.reload!(competition).data_version == 4

      assert_received {:registration_decided, %{status: :rejected}}
      assert_received {:registration_decided, %{status: :rejected}}
    end

    test "requires a non-blank reason, owner and pending status", %{
      organizer: organizer,
      competitor: competitor,
      other: other
    } do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)
      {:ok, registration} = Registrations.submit_registration(competitor, competition.id, ids)

      assert {:error, changeset} =
               Registrations.reject_registration(organizer, registration.id, "   ")

      assert %{rejection_reason: [_]} = errors_on(changeset)
      assert {:error, :forbidden} = Registrations.reject_registration(other, registration.id, "x")

      {:ok, _} = Registrations.reject_registration(organizer, registration.id, "plno")

      assert {:error, changeset} =
               Registrations.reject_registration(organizer, registration.id, "znovu")

      assert %{status: [_]} = errors_on(changeset)
    end
  end

  # -- UC07 -------------------------------------------------------------------------

  describe "cancel_registration/2 (UC07)" do
    test "cancels the own pending registration with event and version bump", %{
      organizer: organizer,
      competitor: competitor
    } do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)
      {:ok, registration} = Registrations.submit_registration(competitor, competition.id, ids)
      subscribe(registration)

      assert {:ok, cancelled} = Registrations.cancel_registration(competitor, registration.id)
      assert cancelled.status == :cancelled
      assert Repo.reload!(competition).data_version == 4

      assert_received {:registration_cancelled, %{status: :cancelled, user_id: user_id}}
      assert user_id == competitor.id
      assert_received {:registration_cancelled, %{status: :cancelled}}
    end

    test "cancelling an approved registration frees its capacity", %{
      organizer: organizer,
      competitor: competitor,
      other: other
    } do
      %{competition: competition, offered_ids: ids} =
        published_competition(organizer, capacity: 1)

      {:ok, first} = Registrations.submit_registration(competitor, competition.id, ids)
      {:ok, second} = Registrations.submit_registration(other, competition.id, ids)
      {:ok, _} = Registrations.approve_registration(organizer, first.id)

      assert {:ok, _cancelled} = Registrations.cancel_registration(competitor, first.id)

      assert {:ok, approved} = Registrations.approve_registration(organizer, second.id)
      assert approved.status == :approved
    end

    test "allows only the owner, before start, within the window, from pending/approved", %{
      organizer: organizer,
      competitor: competitor,
      other: other
    } do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)
      {:ok, registration} = Registrations.submit_registration(competitor, competition.id, ids)

      assert {:error, :forbidden} = Registrations.cancel_registration(other, registration.id)

      # Window closed / competition no longer published → state error.
      past_deadline =
        Fixtures.competition(organizer, status: :published)
        |> then(fn c ->
          c
          |> Ecto.Changeset.change(
            registration_deadline: DateTime.add(DateTime.utc_now(:second), -3600, :second)
          )
          |> Repo.update!()
        end)

      late = Fixtures.registration(past_deadline, competitor, status: :approved)
      assert {:error, changeset} = Registrations.cancel_registration(competitor, late.id)
      assert %{status: [_]} = errors_on(changeset)

      running = Fixtures.competition(organizer, status: :running)
      in_running = Fixtures.registration(running, competitor, status: :approved)
      assert {:error, changeset} = Registrations.cancel_registration(competitor, in_running.id)
      assert %{status: [_]} = errors_on(changeset)

      # rejected → cancelled is not a valid transition
      rejected =
        Fixtures.registration(competition, other, status: :rejected, rejection_reason: "x")

      assert {:error, changeset} = Registrations.cancel_registration(other, rejected.id)
      assert %{status: [_]} = errors_on(changeset)

      # and cancellation is not repeatable
      {:ok, cancelled} = Registrations.cancel_registration(competitor, registration.id)
      assert {:error, changeset} = Registrations.cancel_registration(competitor, cancelled.id)
      assert %{status: [_]} = errors_on(changeset)
    end
  end

  # -- reads ------------------------------------------------------------------------

  describe "registration reads" do
    test "list_competition_registrations is owner-only", %{
      organizer: organizer,
      competitor: competitor,
      other: other
    } do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)
      {:ok, _} = Registrations.submit_registration(competitor, competition.id, ids)

      assert {:ok, [registration]} =
               Registrations.list_competition_registrations(organizer, competition.id)

      assert registration.user.id == competitor.id

      assert {:error, :forbidden} =
               Registrations.list_competition_registrations(other, competition.id)

      assert {:error, :not_found} =
               Registrations.list_competition_registrations(organizer, 987_654)
    end

    test "list_user_registrations returns the user's own registrations", %{
      organizer: organizer,
      competitor: competitor
    } do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)
      {:ok, _} = Registrations.submit_registration(competitor, competition.id, ids)

      assert {:ok, [%Registration{} = own]} = Registrations.list_user_registrations(competitor)
      assert own.competition.id == competition.id

      assert {:ok, []} = Registrations.list_user_registrations(organizer)
    end
  end

  # -- T3C: canonical demo actors (AM3) -------------------------------------------

  describe "canonical demo actors (AM3)" do
    test "the selected stored id owns submissions and decisions", %{
      organizer: organizer,
      competitor: competitor
    } do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)

      # Submitting "as" the competitor (any forged fields) selects that id —
      # the registration belongs to the stored user behind the id.
      forged = %{competitor | can_organize: true, name: "Forged", email: "forged@test.cz"}

      assert {:ok, registration} = Registrations.submit_registration(forged, competition.id, ids)
      assert registration.user_id == competitor.id

      # Selecting the organizer's id (forged caller fields) can decide.
      assert {:ok, _} =
               Registrations.approve_registration(
                 %{competitor | id: organizer.id, can_organize: false},
                 registration.id
               )

      # Selecting a non-owner id (forged capability) stays forbidden.
      other = Fixtures.user()
      {:ok, second} = Registrations.submit_registration(other, competition.id, ids)

      assert {:error, :forbidden} =
               Registrations.approve_registration(
                 %{organizer | id: competitor.id, can_organize: true},
                 second.id
               )
    end

    test "unknown, deleted and malformed selections are bounded errors", %{organizer: organizer} do
      %{competition: competition, offered_ids: ids} = published_competition(organizer)

      assert {:error, :not_found} =
               Registrations.submit_registration(987_654, competition.id, ids)

      ghost = Fixtures.user()
      Repo.delete!(ghost)
      assert {:error, :not_found} = Registrations.submit_registration(ghost, competition.id, ids)

      assert {:error, :invalid_actor} =
               Registrations.submit_registration(nil, competition.id, ids)

      assert {:error, :invalid_actor} =
               Registrations.submit_registration("5", competition.id, ids)

      assert {:error, :invalid_actor} =
               Registrations.submit_registration(%CubeMeet.Accounts.User{}, competition.id, ids)
    end
  end
end
