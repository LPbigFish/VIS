defmodule CubeMeet.Competitions.CompetitionQuery do
  @moduledoc """
  Named queries for competition reads (UC01/UC06): the public catalog with
  free-capacity accounting, an organizer's own drafts, and the offered
  discipline bindings.
  """

  import Ecto.Query

  alias CubeMeet.Competitions.{Competition, CompetitionDiscipline}
  alias CubeMeet.Registrations.Registration

  @doc """
  Catalog rows: public competitions only (drafts are never public),
  optionally filtered by status, with approved-registration count, oldest
  start first, bounded by limit/offset.
  """
  @spec public_with_approved_count(atom() | nil, pos_integer(), non_neg_integer()) ::
          Ecto.Query.t()
  def public_with_approved_count(status, limit, offset) do
    from(c in Competition,
      left_join: r in Registration,
      on: r.competition_id == c.id and r.status == :approved,
      group_by: c.id,
      order_by: [asc: c.starts_at, asc: c.id],
      limit: ^limit,
      offset: ^offset,
      select: {c, count(r.id)}
    )
    |> filter_status(status)
  end

  @doc "An organizer's competitions in ALL states, oldest first (owner console)."
  @spec own_all(pos_integer()) :: Ecto.Query.t()
  def own_all(organizer_id) do
    from(c in Competition,
      where: c.organizer_id == ^organizer_id,
      order_by: [desc: c.status == :draft, asc: c.starts_at, asc: c.id],
      select: c
    )
  end

  @doc """
  Owner-console read: one competition's registrations with the competitor
  name and their selected discipline names (public-safe fields only).
  """
  @spec registrations_with_details(pos_integer()) :: Ecto.Query.t()
  def registrations_with_details(competition_id) do
    from(r in Registration,
      join: u in CubeMeet.Accounts.User,
      on: u.id == r.user_id,
      left_join: p in CubeMeet.Registrations.DisciplineParticipation,
      on: p.registration_id == r.id,
      left_join: cd in CompetitionDiscipline,
      on: cd.id == p.competition_discipline_id,
      left_join: d in CubeMeet.Competitions.Discipline,
      on: d.id == cd.discipline_id,
      where: r.competition_id == ^competition_id,
      group_by: [r.id, u.name],
      order_by: [asc: r.id],
      select: %{
        registration: r,
        user_name: u.name,
        disciplines: coalesce(fragment("group_concat(?, ';')", d.name), "")
      }
    )
  end

  @doc "An organizer's own drafts, newest first (never shown publicly)."
  @spec own_drafts(pos_integer()) :: Ecto.Query.t()
  def own_drafts(organizer_id) do
    from(c in Competition,
      where: c.organizer_id == ^organizer_id and c.status == :draft,
      order_by: [desc: c.id]
    )
  end

  @doc "The discipline bindings offered by one competition, stable order."
  @spec offered(pos_integer()) :: Ecto.Query.t()
  def offered(competition_id) do
    from(cd in CompetitionDiscipline,
      where: cd.competition_id == ^competition_id,
      order_by: [asc: cd.id]
    )
  end

  defp filter_status(query, nil), do: from(c in query, where: c.status != :draft)
  defp filter_status(query, status), do: from(c in query, where: c.status == ^status)
end
