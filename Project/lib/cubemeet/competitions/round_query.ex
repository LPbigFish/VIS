defmodule CubeMeet.Competitions.RoundQuery do
  @moduledoc """
  Named queries for the round lifecycle (UC08): the registration state a
  start depends on and the expected participants of a round's discipline.
  """

  import Ecto.Query

  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}

  @doc "Unresolved (pending) registration count of a competition."
  @spec pending_registration_count(pos_integer()) :: Ecto.Query.t()
  def pending_registration_count(competition_id) do
    from(r in Registration,
      where: r.competition_id == ^competition_id and r.status == :pending,
      select: count()
    )
  end

  @doc """
  Approved participations of one competition discipline, stable order —
  the expected participants a round start creates `RoundResult`s for.
  """
  @spec approved_participations(pos_integer()) :: Ecto.Query.t()
  def approved_participations(competition_discipline_id) do
    from(p in DisciplineParticipation,
      join: r in Registration,
      on: r.id == p.registration_id and r.status == :approved,
      where: p.competition_discipline_id == ^competition_discipline_id,
      order_by: [asc: p.id],
      select: p
    )
  end

  @doc """
  Expected approved participations of the round's discipline WITHOUT their
  own decided (complete/dnf/dns) result. Closure requires this to be empty:
  a decided result belonging to a different participation (e.g. a rejected
  registration) never substitutes for an expected participant, and an
  absent or unfinished result is undecided.
  """
  @spec undecided_expected_results(pos_integer(), pos_integer()) :: Ecto.Query.t()
  def undecided_expected_results(round_id, competition_discipline_id) do
    from(p in DisciplineParticipation,
      join: r in Registration,
      on: r.id == p.registration_id and r.status == :approved,
      left_join: rr in CubeMeet.Results.RoundResult,
      on:
        rr.discipline_participation_id == p.id and rr.round_id == ^round_id and
          rr.result_status in [:complete, :dnf, :dns],
      where: p.competition_discipline_id == ^competition_discipline_id and is_nil(rr.id),
      select: count()
    )
  end

  @doc """
  Active recorder assignments of one round with the user names (owner view).
  """
  @spec active_recorders(pos_integer()) :: Ecto.Query.t()
  def active_recorders(round_id) do
    from(ra in CubeMeet.Competitions.RecorderAssignment,
      join: u in CubeMeet.Accounts.User,
      on: u.id == ra.user_id,
      where: ra.round_id == ^round_id and ra.is_active == true,
      order_by: [asc: ra.id],
      select: %{user_id: u.id, user_name: u.name, assigned_at: ra.assigned_at}
    )
  end

  @doc """
  All rounds of one competition with their discipline name, stable order —
  the public rounds listing (facade whitelists the exposed fields).
  """
  @spec list_with_discipline(pos_integer()) :: Ecto.Query.t()
  def list_with_discipline(competition_id) do
    from(r in CubeMeet.Competitions.Round,
      join: cd in CubeMeet.Competitions.CompetitionDiscipline,
      on: cd.id == r.competition_discipline_id,
      join: d in CubeMeet.Competitions.Discipline,
      on: d.id == cd.discipline_id,
      where: r.competition_id == ^competition_id,
      order_by: [asc: d.id, asc: r.number],
      select: {r, d.name}
    )
  end

  @doc """
  T9 recorder discovery: rounds with an ACTIVE recorder assignment for one
  user (draft competitions invisible), with the ids/names the recorder
  console needs. Authorization to WRITE is still re-checked per operation
  by `ResultService`.
  """
  @spec rounds_for_recorder(pos_integer()) :: Ecto.Query.t()
  def rounds_for_recorder(user_id) do
    from(r in CubeMeet.Competitions.Round,
      join: ra in CubeMeet.Competitions.RecorderAssignment,
      on: ra.round_id == r.id and ra.user_id == ^user_id and ra.is_active == true,
      join: cd in CubeMeet.Competitions.CompetitionDiscipline,
      on: cd.id == r.competition_discipline_id,
      join: d in CubeMeet.Competitions.Discipline,
      on: d.id == cd.discipline_id,
      join: c in CubeMeet.Competitions.Competition,
      on: c.id == r.competition_id and c.status != :draft,
      order_by: [asc: c.id, asc: d.id, asc: r.number],
      select: %{
        id: r.id,
        competition_id: c.id,
        competition_name: c.name,
        competition_status: c.status,
        discipline_name: d.name,
        number: r.number,
        status: r.status,
        format: r.format,
        attempt_count: r.attempt_count
      }
    )
  end
end
