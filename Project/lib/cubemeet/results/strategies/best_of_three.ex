defmodule CubeMeet.Results.Strategies.BestOfThree do
  @moduledoc """
  Best of Three (spec §11): exactly three attempts; the best valid
  effective time is the result, penalties included. Without any valid
  attempt the result is invalid; three DNS means the competitor did not
  start. Second strategy demonstrating the Strategy extension point.
  """

  @behaviour CubeMeet.Results.RankingStrategy

  alias CubeMeet.Results.RankingStrategy

  @required 3

  @impl true
  def calculate(attempts) do
    if length(attempts) == @required do
      best = RankingStrategy.best_single_time(attempts)

      status =
        cond do
          best != nil -> :complete
          Enum.all?(attempts, &(&1.status == :dns)) -> :dns
          true -> :dnf
        end

      {:ok, %{best_time: best, average: nil, result_status: status}}
    else
      {:error, :incomplete}
    end
  end

  @impl true
  def ranking_key(result), do: RankingStrategy.result_key(result)
end
