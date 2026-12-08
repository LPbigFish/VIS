defmodule CubeMeet.ResultsFlow do
  @moduledoc """
  Context-driven seeding for UC05/UC10 tests (phases 7–8): publishes a
  competition, registers/approves participants, assigns the recorder and
  starts the round through the public facades only, so tests exercise real
  context reads and writes. Row-level fixtures are used only to arrange
  states no context path produces (e.g. an approved participation missing
  its entire expected result).
  """

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Registrations, Results}
  alias CubeMeet.Competitions.{CompetitionQuery, Round}
  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}
  alias CubeMeet.Results.RoundResult
  alias CubeMeet.Repo

  @doc "Published competition with one Ao5 round and its offered discipline ids."
  @spec published_competition(keyword()) :: map()
  def published_competition(opts \\ []) do
    organizer = Fixtures.organizer()
    capacity = Keyword.get(opts, :capacity, 4)

    discipline =
      Fixtures.discipline(scoring_method: Keyword.get(opts, :scoring_method, :average_of_five))

    attrs =
      Fixtures.valid_competition_attrs()
      |> Map.put(:capacity, capacity)
      |> Map.put(:discipline_ids, [discipline.id])

    {:ok, competition} = Competitions.create_competition(organizer, attrs)
    {:ok, competition} = Competitions.publish_competition(organizer, competition.id)

    round = Repo.one!(from(r in Round, where: r.competition_id == ^competition.id, select: r))
    offered = CompetitionQuery.offered(competition.id) |> Repo.all() |> Enum.map(& &1.id)

    %{organizer: organizer, competition: competition, round: round, offered_ids: offered}
  end

  @doc """
  Approves each given participant (context), assigns the organizer as the
  round's recorder and starts the round (UC03/UC08). Returns the base map
  plus the participants.
  """
  @spec start_with_participants(map(), [%{user: CubeMeet.Accounts.User.t()}]) :: map()
  def start_with_participants(base, participants) do
    Enum.each(participants, fn %{user: user} ->
      {:ok, _} = Registrations.submit_registration(user, base.competition.id, base.offered_ids)

      registration =
        Repo.get_by!(Registration, competition_id: base.competition.id, user_id: user.id)

      {:ok, _} = Registrations.approve_registration(base.organizer, registration.id)
    end)

    {:ok, _} = Competitions.assign_recorder(base.organizer, base.round.id, base.organizer.id)
    {:ok, _} = Competitions.start_round(base.organizer, base.round.id)

    Map.put(base, :participants, participants)
  end

  @doc "The round result of one competitor in the round."
  @spec round_result_for_user(pos_integer(), pos_integer()) :: RoundResult.t()
  def round_result_for_user(round_id, user_id) do
    Repo.one!(
      from(rr in RoundResult,
        join: p in DisciplineParticipation,
        on: p.id == rr.discipline_participation_id,
        join: reg in Registration,
        on: reg.id == p.registration_id,
        where: rr.round_id == ^round_id and reg.user_id == ^user_id,
        select: rr
      )
    )
  end

  @doc """
  Records all required Ao5 attempts for one result through UC04. `:dns`
  records carry no time; every other status carries the given time.
  """
  @spec record_all(CubeMeet.Accounts.User.t(), RoundResult.t(), [pos_integer()], atom()) :: :ok
  def record_all(recorder, round_result, times, status \\ :ok) do
    times
    |> Enum.with_index(1)
    |> Enum.each(fn {time, number} ->
      attrs = %{attempt_number: number, status: status}
      attrs = if status == :dns, do: attrs, else: Map.put(attrs, :time_cs, time)
      {:ok, _} = Results.record_attempt(recorder, round_result.id, attrs)
    end)

    :ok
  end
end
