defmodule CubeMeet.Results.Strategies.AverageOfFive do
  @moduledoc """
  Average of Five (spec §11): exactly five attempts; drop the best and the
  worst, average the middle three (nearest centisecond, integer arithmetic:
  `div(2 * sum + 3, 6)` — exact `.5` ties cannot occur). Invalid attempts
  (DNF/DNS, including a DNF's recorded measured time) rank worse than any
  valid time: one invalid can be trimmed away as the worst, two or more
  make the average invalid. Five DNS means the competitor did not start.
  """

  @behaviour CubeMeet.Results.RankingStrategy

  alias CubeMeet.Results.RankingStrategy

  @required 5
  @invalid {1, 0}

  @impl true
  def calculate(attempts) do
    if length(attempts) == @required do
      graded =
        attempts
        |> Enum.map(&grade/1)
        |> Enum.sort()

      best = best_valid(graded)

      middle =
        graded
        |> Enum.drop(1)
        |> Enum.take(@required - 2)

      average =
        if Enum.any?(middle, &(&1 == @invalid)) do
          nil
        else
          middle |> Enum.map(&elem(&1, 1)) |> Enum.sum() |> div_rounded()
        end

      status =
        cond do
          average != nil -> :complete
          Enum.all?(attempts, &(&1.status == :dns)) -> :dns
          true -> :dnf
        end

      {:ok, %{best_time: best, average: average, result_status: status}}
    else
      {:error, :incomplete}
    end
  end

  @impl true
  def ranking_key(result), do: RankingStrategy.result_key(result)

  # Best valid single time (the trimmed best), nil when nothing is valid.
  defp best_valid([{0, time} | _]), do: time
  defp best_valid(_graded), do: nil

  defp grade(attempt) do
    case CubeMeet.Results.Attempt.effective_time(attempt) do
      :invalid -> @invalid
      time -> {0, time}
    end
  end

  # Nearest centisecond with pure integer arithmetic (halves impossible).
  defp div_rounded(sum), do: div(2 * sum + 3, 6)
end
