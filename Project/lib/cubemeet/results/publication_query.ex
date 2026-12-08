defmodule CubeMeet.Results.PublicationQuery do
  @moduledoc """
  Publication completeness queries (UC05, phase 8): identity-derived
  expected participation/result checks and per-result attempt completeness
  for the competition's rounds.
  """

  import Ecto.Query

  alias CubeMeet.Competitions.{CompetitionDiscipline, Round}
  alias CubeMeet.Repo
  alias CubeMeet.Results.{Attempt, RoundResult}

  @doc "All rounds of one competition with their discipline, stable order."
  @spec rounds_with_discipline(pos_integer()) :: [map()]
  def rounds_with_discipline(competition_id) do
    from(r in Round,
      join: cd in CompetitionDiscipline,
      on: cd.id == r.competition_discipline_id,
      join: d in CubeMeet.Competitions.Discipline,
      on: d.id == cd.discipline_id,
      where: r.competition_id == ^competition_id,
      order_by: [asc: d.id, asc: r.number],
      select: %{
        id: r.id,
        competition_discipline_id: r.competition_discipline_id,
        status: r.status,
        format: r.format,
        number: r.number,
        discipline_name: d.name
      }
    )
    |> Repo.all()
  end

  @doc """
  Ids of CONFIGURED CompetitionDisciplines of one competition that have NO
  round row at all (missing expected structure, spec §7/§8). Multi-round
  disciplines are fine — only the total absence of rounds for a configured
  binding blocks publication. Shared by the preview and the confirm
  revalidation so both see the same structure check.
  """
  @spec competition_disciplines_without_round(pos_integer()) :: [pos_integer()]
  def competition_disciplines_without_round(competition_id) do
    from(cd in CompetitionDiscipline,
      left_join: r in Round,
      on: r.competition_discipline_id == cd.id,
      where: cd.competition_id == ^competition_id,
      group_by: cd.id,
      having: count(r.id) == 0,
      select: cd.id
    )
    |> Repo.all()
  end

  @doc """
  Results of one round with fewer recorded attempts than the round format
  requires — identity-checked per round result (spec: missing attempts).
  """
  @spec missing_attempt_entries([pos_integer()]) :: [map()]
  def missing_attempt_entries(round_ids)

  def missing_attempt_entries([]), do: []

  def missing_attempt_entries(round_ids) do
    from(rr in RoundResult,
      join: r in Round,
      on: r.id == rr.round_id,
      left_join: a in Attempt,
      on: a.round_result_id == rr.id,
      where: rr.round_id in ^round_ids,
      group_by: [rr.id, rr.round_id, r.attempt_count],
      having: count(a.id) < r.attempt_count,
      select: %{
        round_id: rr.round_id,
        round_result_id: rr.id,
        recorded: count(a.id),
        required: r.attempt_count
      }
    )
    |> Repo.all()
  end
end
