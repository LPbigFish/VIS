defmodule CubeMeet.Results.RoundPersistence do
  @moduledoc """
  The single place derived result values are persisted.
  """

  import Ecto.Query

  alias CubeMeet.Competitions.Round
  alias CubeMeet.Repo
  alias CubeMeet.Results.{Ranking, RankingStrategy, RoundResult, RoundResultQuery}

  @doc """
  Recalculates one result from its stored attempts.
  """
  @spec recalculate_result(RoundResult.t(), module()) :: RoundResult.t()
  def recalculate_result(result, strategy) do
    attempts = RoundResultQuery.attempts_for(result.id) |> Repo.all()
    {:ok, recalculated} = RoundResult.recalculate(result, attempts, strategy)

    {1, _} =
      Repo.update_all(
        from(rr in RoundResult, where: rr.id == ^recalculated.id),
        set: [
          best_time_cs: recalculated.best_time_cs,
          average_time_cs: recalculated.average_time_cs,
          result_status: recalculated.result_status
        ],
        inc: [calculation_version: 1]
      )

    Repo.reload!(recalculated)
  end

  @doc "Ranks one round from its persisted results and stores the rankings."
  @spec rank_round(pos_integer(), module()) :: :ok
  def rank_round(round_id, strategy) do
    rankings = RoundResultQuery.for_round(round_id) |> Repo.all() |> Ranking.rank(strategy)

    Enum.each(rankings, fn
      {id, nil} ->
        Repo.update_all(
          from(rr in RoundResult, where: rr.id == ^id, update: [set: [ranking: nil]]),
          []
        )

      {id, rank} ->
        Repo.update_all(
          from(rr in RoundResult, where: rr.id == ^id, update: [set: [ranking: ^rank]]),
          []
        )
    end)

    :ok
  end

  @doc """
  Final recompute of EVERY result of a round from its attempts.
  """
  @spec recompute_round(Round.t()) :: :ok
  def recompute_round(round) do
    strategy = RankingStrategy.for_format(round.format)

    RoundResultQuery.for_round(round.id)
    |> Repo.all()
    |> Enum.each(&recalculate_result(&1, strategy))

    rank_round(round.id, strategy)
  end
end
