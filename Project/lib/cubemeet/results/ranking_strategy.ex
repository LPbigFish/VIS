defmodule CubeMeet.Results.RankingStrategy do
  @moduledoc """
  Typed scoring strategy behaviour (GoF strategy)
  """

  alias CubeMeet.Results.Attempt

  @callback calculate([Attempt.t()]) ::
              {:ok,
               %{best_time: integer() | nil, average: integer() | nil, result_status: atom()}}
              | {:error, :incomplete}

  @callback ranking_key(map()) :: [term()]

  @formats %{
    average_of_five: CubeMeet.Results.Strategies.AverageOfFive,
    best_of_three: CubeMeet.Results.Strategies.BestOfThree,
    mean_of_three: CubeMeet.Results.Strategies.MeanOfThree
  }

  @doc "Static format→strategy mapping."
  @spec for_format(atom()) :: module()
  def for_format(format) when is_map_key(@formats, format), do: Map.fetch!(@formats, format)

  @doc """
  Best valid single time across attempts.
  """
  @spec best_single_time([Attempt.t()]) :: integer() | nil
  def best_single_time(attempts) do
    attempts
    |> Enum.map(&Attempt.effective_time/1)
    |> Enum.filter(&is_integer/1)
    |> case do
      [] -> nil
      times -> Enum.min(times)
    end
  end

  @doc """
  Shared ranking-key.
  """
  @spec result_key(map()) :: [term()] | nil
  def result_key(%{result_status: :complete} = result),
    do: [0, result.average_time_cs, result.best_time_cs || 0]

  def result_key(%{result_status: status} = result) when status in [:dnf, :dns],
    do: [1, result.best_time_cs || 9_999_999_999]

  def result_key(%{result_status: status}) when status in [:pending, :in_progress], do: nil
end
