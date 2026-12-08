defmodule CubeMeet.Results.RoundResultQuery do
  @moduledoc """
  Named queries for attempt recording and recalculation (UC04/UC09): a
  result's attempts and all results of one round (ranking basis).
  """

  import Ecto.Query

  alias CubeMeet.Accounts.User
  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}
  alias CubeMeet.Results.{Attempt, RoundResult}

  @doc "All attempts of one result, in attempt-number order."
  @spec attempts_for(pos_integer()) :: Ecto.Query.t()
  def attempts_for(round_result_id) do
    from(a in Attempt,
      where: a.round_result_id == ^round_result_id,
      order_by: [asc: a.attempt_number]
    )
  end

  @doc "All results of one round (the ranking basis)."
  @spec for_round(pos_integer()) :: Ecto.Query.t()
  def for_round(round_id) do
    from(rr in RoundResult, where: rr.round_id == ^round_id, order_by: [asc: rr.id])
  end

  @doc """
  Round results of one round with the competitor identity (public name/id)
  for the §17 round-results resource; stable result order.
  """
  @spec for_round_with_user(pos_integer()) :: Ecto.Query.t()
  def for_round_with_user(round_id) do
    from(rr in RoundResult,
      join: p in DisciplineParticipation,
      on: p.id == rr.discipline_participation_id,
      join: reg in Registration,
      on: reg.id == p.registration_id,
      join: u in User,
      on: u.id == reg.user_id,
      where: rr.round_id == ^round_id,
      order_by: [asc: rr.id],
      select: %{result: rr, user_id: u.id, user_name: u.name}
    )
  end
end
