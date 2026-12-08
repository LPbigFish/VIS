defmodule CubeMeet.Results.AttemptQuery do
  @moduledoc """
  Attempt reads for the §17 API: the authorization context of one attempt
  (its round and competition owner) and the append-only audit trail.
  """

  import Ecto.Query

  alias CubeMeet.Competitions.{Competition, RecorderAssignment, Round}
  alias CubeMeet.Repo
  alias CubeMeet.Results.{Attempt, AttemptChange, RoundResult}

  @doc """
  One attempt with its round id and the competition owner id — everything
  the owner-or-active-recorder history authorization needs, one query.
  """
  @spec attempt_context(pos_integer()) :: map() | nil
  def attempt_context(attempt_id) do
    from(a in Attempt,
      join: rr in RoundResult,
      on: rr.id == a.round_result_id,
      join: r in Round,
      on: r.id == rr.round_id,
      join: c in Competition,
      on: c.id == r.competition_id,
      where: a.id == ^attempt_id,
      select: %{attempt: a, round_id: r.id, owner_id: c.organizer_id}
    )
    |> Repo.one()
  end

  @doc "Append-only audit trail of one attempt, oldest first."
  @spec changes_for(pos_integer()) :: Ecto.Query.t()
  def changes_for(attempt_id) do
    from(ch in AttemptChange,
      where: ch.attempt_id == ^attempt_id,
      order_by: [asc: ch.id]
    )
  end

  @doc "Is the user an ACTIVE recorder assigned to exactly this round?"
  @spec active_recorder?(pos_integer(), pos_integer()) :: boolean()
  def active_recorder?(round_id, user_id) do
    Repo.exists?(
      from(ra in RecorderAssignment,
        where: ra.round_id == ^round_id and ra.user_id == ^user_id and ra.is_active == true
      )
    )
  end
end
