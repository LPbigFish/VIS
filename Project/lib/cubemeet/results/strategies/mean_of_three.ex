defmodule CubeMeet.Results.Strategies.MeanOfThree do
  @moduledoc """
  Mean of Three (6×6×6): exactly three attempts; the arithmetic mean of ALL
  three effective times — no trimming — rounded to the nearest centisecond
  with pure integer arithmetic (`div(2 * sum + 3, 6)`; exact `.5` ties cannot
  occur because sum/3 has only thirds). Penalties count through the effective
  time. Any DNF/DNS invalidates the mean (all three DNS means the competitor
  did not start, otherwise DNF); a DNF's recorded measured time is ignored.
  Ranking uses the shared averaged key: mean, then best valid single.
  """

  @behaviour CubeMeet.Results.RankingStrategy

  alias CubeMeet.Results.RankingStrategy

  @required 3

  @impl true
  def calculate(attempts) do
    if length(attempts) == @required do
      best = RankingStrategy.best_single_time(attempts)

      average =
        attempts
        |> Enum.map(&CubeMeet.Results.Attempt.effective_time/1)
        |> Enum.map(&valid_time/1)

      status =
        cond do
          Enum.all?(average, &is_integer/1) ->
            :complete

          Enum.all?(attempts, &(&1.status == :dns)) ->
            :dns

          true ->
            :dnf
        end

      {:ok, %{best_time: best, average: mean(average), result_status: status}}
    else
      {:error, :incomplete}
    end
  end

  @impl true
  def ranking_key(result), do: RankingStrategy.result_key(result)

  defp valid_time(:invalid), do: nil
  defp valid_time(time), do: time

  # Mean of the three valid times, nearest centisecond (integer arithmetic;
  # exact halves cannot occur — thirds only).
  defp mean([a, b, c]) when is_integer(a) and is_integer(b) and is_integer(c),
    do: div(2 * (a + b + c) + 3, 6)

  defp mean(_invalid_times), do: nil
end
