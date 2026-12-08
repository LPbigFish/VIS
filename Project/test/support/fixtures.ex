defmodule CubeMeet.Fixtures do
  @moduledoc """
  Minimal DB fixtures for integrity and use-case tests: direct struct
  inserts (no changesets) so tests exercise the database constraints
  themselves. Later phases build on these helpers.
  """

  alias CubeMeet.Accounts.User

  alias CubeMeet.Competitions.{
    Competition,
    CompetitionDiscipline,
    Discipline,
    Round
  }

  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}
  alias CubeMeet.Results.{Attempt, RoundResult}
  alias CubeMeet.Repo

  @doc "Unique suffix so fixtures never collide inside or across tests."
  def unique, do: System.unique_integer([:positive])

  @doc "Valid UC01 draft attributes for the Competitions context."
  def valid_competition_attrs do
    now = DateTime.utc_now(:second)

    %{
      name: "Soutěž #{unique()}",
      location: "Brno",
      capacity: 4,
      starts_at: DateTime.add(now, 86_400, :second),
      ends_at: DateTime.add(now, 172_800, :second),
      registration_deadline: DateTime.add(now, 43_200, :second)
    }
  end

  def user(attrs \\ %{}) do
    defaults = %{
      name: "Uživatel #{unique()}",
      email: "user-#{unique()}@test.cz",
      can_organize: false
    }

    Repo.insert!(struct(User, Map.merge(defaults, Map.new(attrs))))
  end

  def organizer, do: user(can_organize: true)

  def competition(organizer, attrs \\ %{}) do
    now = DateTime.utc_now(:second)

    defaults = %{
      organizer_id: organizer.id,
      name: "Soutěž #{unique()}",
      location: "Brno",
      starts_at: now,
      ends_at: DateTime.add(now, 86_400, :second),
      registration_deadline: now,
      capacity: 4,
      status: :draft
    }

    Repo.insert!(struct(Competition, Map.merge(defaults, Map.new(attrs))))
  end

  def discipline(attrs \\ %{}) do
    defaults = %{
      name: "Disciplína #{unique()}",
      puzzle_type: "3x3x3",
      scoring_method: :average_of_five
    }

    Repo.insert!(struct(Discipline, Map.merge(defaults, Map.new(attrs))))
  end

  def competition_discipline(competition, discipline \\ nil, attrs \\ %{}) do
    discipline = discipline || discipline_fixture()

    defaults = %{
      competition_id: competition.id,
      discipline_id: discipline.id
    }

    Repo.insert!(struct(CompetitionDiscipline, Map.merge(defaults, Map.new(attrs))))
  end

  defp discipline_fixture, do: discipline()

  def round(competition_discipline, competition, attrs \\ %{}) do
    defaults = %{
      competition_discipline_id: competition_discipline.id,
      competition_id: competition.id,
      number: 1,
      name: "Finále",
      status: :scheduled,
      format: :average_of_five,
      attempt_count: 5
    }

    Repo.insert!(struct(Round, Map.merge(defaults, Map.new(attrs))))
  end

  def registration(competition, user, attrs \\ %{}) do
    defaults = %{
      competition_id: competition.id,
      user_id: user.id,
      submitted_at: DateTime.utc_now(:second),
      status: :pending
    }

    Repo.insert!(struct(Registration, Map.merge(defaults, Map.new(attrs))))
  end

  def participation(registration, competition_discipline, attrs \\ %{}) do
    defaults = %{
      registration_id: registration.id,
      competition_discipline_id: competition_discipline.id,
      competition_id: registration.competition_id
    }

    Repo.insert!(struct(DisciplineParticipation, Map.merge(defaults, Map.new(attrs))))
  end

  def round_result(round, participation, attrs \\ %{}) do
    defaults = %{
      round_id: round.id,
      discipline_participation_id: participation.id,
      competition_discipline_id: round.competition_discipline_id,
      result_status: :pending
    }

    Repo.insert!(struct(RoundResult, Map.merge(defaults, Map.new(attrs))))
  end

  def attempt(round_result, number, attrs \\ %{}) do
    defaults = %{
      round_result_id: round_result.id,
      attempt_number: number,
      time_cs: 1000,
      penalty_seconds: 0,
      status: :ok
    }

    Repo.insert!(struct(Attempt, Map.merge(defaults, Map.new(attrs))))
  end

  @doc """
  Full consistent chain: organizer → competition → discipline binding →
  round → registration → participation → round result → one attempt.
  """
  def full_chain do
    organizer = organizer()
    competitor = user()
    competition = competition(organizer, status: :published)
    cd = competition_discipline(competition)
    round = round(cd, competition)
    registration = registration(competition, competitor, status: :approved)
    participation = participation(registration, cd)
    result = round_result(round, participation)
    attempt = attempt(result, 1)

    %{
      organizer: organizer,
      competitor: competitor,
      competition: competition,
      competition_discipline: cd,
      round: round,
      registration: registration,
      participation: participation,
      round_result: result,
      attempt: attempt
    }
  end
end
