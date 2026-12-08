defmodule CubeMeet.Results.PublicQuery do
  @moduledoc """
  Named queries and consistent-snapshot loaders for public result read
  models (UC10, phase 7). DTOs expose only public fields (ids, names, times,
  statuses, ranking, version, finality) — never private user data, audit
  maps or draft competitions. Snapshots read version and data inside ONE
  transaction so they are always DB-consistent.
  """

  import Ecto.Query

  alias CubeMeet.Accounts.User
  alias CubeMeet.Competitions.{Competition, CompetitionDiscipline, Round}
  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}
  alias CubeMeet.Repo
  alias CubeMeet.Results.RoundResult

  @doc "Current data_version of one competition (cheap scalar for cache keys)."
  @spec competition_version(pos_integer()) :: integer()
  def competition_version(competition_id) do
    Repo.one!(from(c in Competition, where: c.id == ^competition_id, select: c.data_version))
  end

  @doc "Round's competition data_version (cache-key scalar)."
  @spec round_version(pos_integer()) :: integer()
  def round_version(round_id) do
    Repo.one!(
      from(r in Round,
        join: c in Competition,
        on: c.id == r.competition_id,
        where: r.id == ^round_id,
        select: c.data_version
      )
    )
  end

  @doc "Visibility gate: the round must exist and its competition not be a draft."
  @spec visible_round(pos_integer()) :: {:ok, Round.t()} | {:error, :not_found}
  def visible_round(round_id) do
    case Repo.one(
           from(r in Round,
             join: c in Competition,
             on: c.id == r.competition_id and c.status != :draft,
             where: r.id == ^round_id,
             select: r
           )
         ) do
      nil -> {:error, :not_found}
      round -> {:ok, round}
    end
  end

  @doc "Visibility gate for the competition itself (drafts do not exist publicly)."
  @spec visible_competition(pos_integer()) :: {:ok, Competition.t()} | {:error, :not_found}
  def visible_competition(competition_id) do
    case Repo.one(
           from(c in Competition,
             where: c.id == ^competition_id and c.status != :draft,
             select: c
           )
         ) do
      nil -> {:error, :not_found}
      competition -> {:ok, competition}
    end
  end

  @doc """
  One consistent snapshot of a round leaderboard: version and entries in a
  single transaction. `final` is true only once the competition is closed;
  entries are provisional before that (UC10).
  """
  @spec round_snapshot(pos_integer()) :: {:ok, %{version: integer(), data: map()}}
  def round_snapshot(round_id) do
    # Read-only snapshot: explicitly DEFERRED (see Repo moduledoc — the
    # global default is IMMEDIATE for business writes).
    Repo.transaction(
      fn ->
        round = Repo.get!(Round, round_id)
        competition = Repo.get!(Competition, round.competition_id)

        %{
          version: competition.data_version,
          data: %{
            round_id: round.id,
            competition_id: competition.id,
            format: round.format,
            status: competition.status,
            final: competition.status == :closed,
            entries: entries_for_round(round.id)
          }
        }
      end,
      mode: :deferred
    )
  end

  @doc """
  One consistent snapshot of the whole competition: every discipline's
  rounds with their leaderboards.
  """
  @spec competition_snapshot(pos_integer()) :: {:ok, %{version: integer(), data: map()}}
  def competition_snapshot(competition_id) do
    # Read-only snapshot: explicitly DEFERRED (global default is IMMEDIATE).
    Repo.transaction(
      fn ->
        competition = Repo.get!(Competition, competition_id)

        rounds =
          from(r in Round,
            join: cd in CompetitionDiscipline,
            on: cd.id == r.competition_discipline_id,
            join: d in CubeMeet.Competitions.Discipline,
            on: d.id == cd.discipline_id,
            where: r.competition_id == ^competition_id,
            order_by: [asc: d.id, asc: r.number],
            select: %{
              round_id: r.id,
              number: r.number,
              format: r.format,
              discipline_id: d.id,
              discipline_name: d.name
            }
          )
          |> Repo.all()

        by_discipline = Enum.group_by(rounds, &{&1.discipline_id, &1.discipline_name})

        disciplines =
          Enum.map(by_discipline, fn {{discipline_id, discipline_name}, rounds} ->
            %{
              discipline_id: discipline_id,
              discipline_name: discipline_name,
              rounds:
                Enum.map(rounds, fn round ->
                  %{
                    round_id: round.round_id,
                    number: round.number,
                    format: round.format,
                    entries: entries_for_round(round.round_id)
                  }
                end)
            }
          end)

        %{
          version: competition.data_version,
          data: %{
            competition_id: competition.id,
            status: competition.status,
            final: competition.status == :closed,
            disciplines: disciplines
          }
        }
      end,
      mode: :deferred
    )
  end

  @doc """
  A competitor's result history across all public (non-draft) competitions,
  each entry carrying its competition's version and finality. Read live —
  the cache holds the round/competition read models, history stays simple.
  """
  @spec user_results(pos_integer()) :: [map()]
  def user_results(user_id) do
    from(rr in RoundResult,
      join: p in DisciplineParticipation,
      on: p.id == rr.discipline_participation_id,
      join: reg in Registration,
      on: reg.id == p.registration_id,
      join: r in Round,
      on: r.id == rr.round_id,
      join: cd in CompetitionDiscipline,
      on: cd.id == r.competition_discipline_id,
      join: d in CubeMeet.Competitions.Discipline,
      on: d.id == cd.discipline_id,
      join: c in Competition,
      on: c.id == r.competition_id,
      where: reg.user_id == ^user_id and c.status != :draft,
      order_by: [asc: c.id, asc: d.id, asc: r.number],
      select: %{
        competition_id: c.id,
        competition_name: c.name,
        competition_status: c.status,
        final: c.status == :closed,
        data_version: c.data_version,
        discipline_name: d.name,
        round_id: r.id,
        round_number: r.number,
        best_time_cs: rr.best_time_cs,
        average_time_cs: rr.average_time_cs,
        ranking: rr.ranking,
        result_status: rr.result_status
      }
    )
    |> Repo.all()
  end

  @doc "Public leaderboard entries of one round (decided first, then by rank)."
  @spec entries_for_round(pos_integer()) :: [map()]
  def entries_for_round(round_id) do
    from(rr in RoundResult,
      join: p in DisciplineParticipation,
      on: p.id == rr.discipline_participation_id,
      join: reg in Registration,
      on: reg.id == p.registration_id,
      join: u in User,
      on: u.id == reg.user_id,
      where: rr.round_id == ^round_id,
      order_by: [desc: is_nil(rr.ranking), asc: rr.ranking, asc: u.id],
      select: %{
        user_id: u.id,
        user_name: u.name,
        best_time_cs: rr.best_time_cs,
        average_time_cs: rr.average_time_cs,
        ranking: rr.ranking,
        result_status: rr.result_status
      }
    )
    |> Repo.all()
  end
end
