defmodule CubeMeetWeb.UiFixtures do
  @moduledoc """
  Real state builders for LiveView tests: users come from `CubeMeet.Fixtures`,
  every competition/registration/result state is built EXCLUSIVELY through
  the public contexts — no fake DB state (T8 §7).
  """

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Registrations, Results}
  alias CubeMeet.Competitions.CompetitionQuery
  alias CubeMeet.Repo

  @doc "Catalog discipline ids of one competition (its configured bindings)."
  def binding_ids(competition_id) do
    CompetitionQuery.offered(competition_id)
    |> Repo.all()
    |> Enum.map(& &1.id)
  end

  def round_for(competition_id, binding_id) do
    Repo.one!(
      from(r in CubeMeet.Competitions.Round,
        where: r.competition_id == ^competition_id and r.competition_discipline_id == ^binding_id
      )
    )
  end

  def draft(organizer, attrs \\ %{}) do
    {scoring_method, attrs} = Map.pop(attrs, :scoring_method, :average_of_five)

    {:ok, competition} =
      Competitions.create_competition(organizer.id, Map.merge(draft_attrs(scoring_method), attrs))

    competition
  end

  def published(organizer, attrs \\ %{}) do
    competition = draft(organizer, attrs)
    {:ok, competition} = Competitions.publish_competition(organizer.id, competition.id)
    competition
  end

  def submit(contestant, competition, binding_ids) do
    {:ok, registration} =
      Registrations.submit_registration(contestant.id, competition.id, binding_ids)

    registration
  end

  def approve(organizer, registration_id),
    do: {:ok, _} = Registrations.approve_registration(organizer.id, registration_id)

  @doc "Records all required attempts of one round result (recorder context)."
  def record_all(recorder, round_id, user_id, time_cs \\ 1234) do
    round = Repo.get!(CubeMeet.Competitions.Round, round_id)

    result =
      Repo.one!(
        from(rr in CubeMeet.Results.RoundResult,
          join: p in CubeMeet.Registrations.DisciplineParticipation,
          on: p.id == rr.discipline_participation_id,
          join: reg in CubeMeet.Registrations.Registration,
          on: reg.id == p.registration_id,
          where: rr.round_id == ^round_id and reg.user_id == ^user_id
        )
      )

    for n <- 1..round.attempt_count do
      {:ok, _} =
        Results.record_attempt(recorder.id, result.id, %{
          attempt_number: n,
          time_cs: time_cs + n,
          status: :ok
        })
    end

    result
  end

  @doc "Full real lifecycle: published → started → recorded → closed round."
  def closed_round(organizer, recorder, contestants, attrs \\ %{}) do
    competition = published(organizer, attrs)
    [binding_id] = binding_ids(competition.id)
    round = round_for(competition.id, binding_id)

    for contestant <- contestants do
      registration = submit(contestant, competition, [binding_id])
      approve(organizer, registration.id)
    end

    {:ok, _} = Competitions.assign_recorder(organizer.id, round.id, recorder.id)
    {:ok, _} = Competitions.start_round(organizer.id, round.id)

    for contestant <- contestants, do: record_all(recorder, round.id, contestant.id)

    {:ok, _} = Competitions.close_round(organizer.id, round.id)

    {:ok, competition} =
      Results.confirm_publication(organizer.id, competition.id, version(competition.id))

    %{competition: competition, round: round, binding_id: binding_id}
  end

  def version(competition_id) do
    Repo.one!(
      from(c in CubeMeet.Competitions.Competition,
        where: c.id == ^competition_id,
        select: c.data_version
      )
    )
  end

  defp draft_attrs(scoring_method) do
    now = DateTime.utc_now(:second)

    %{
      name: "Testovací soutěž #{Fixtures.unique()}",
      location: "Brno",
      capacity: 4,
      starts_at: DateTime.add(now, 7 * 86_400, :second),
      ends_at: DateTime.add(now, 8 * 86_400, :second),
      registration_deadline: DateTime.add(now, 6 * 86_400, :second),
      discipline_ids: [Fixtures.discipline(scoring_method: scoring_method).id]
    }
  end

  def organizer(attrs \\ %{}),
    do: attrs |> Map.new() |> Map.put(:can_organize, true) |> Fixtures.user()

  def user(attrs \\ %{}), do: Fixtures.user(Map.new(attrs))

  def actor_id(user), do: Integer.to_string(user.id)

  @doc "Fresh catalog discipline row (same pattern as CubeMeet.Fixtures)."
  def any_discipline, do: Fixtures.discipline()
end
