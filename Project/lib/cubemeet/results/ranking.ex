defmodule CubeMeet.Results.Ranking do
  @moduledoc """
  Pure round ranking.
  """

  alias CubeMeet.Results.RoundResult

  @doc "Returns `{round_result_id, ranking | nil}` for every given result."
  @spec rank([RoundResult.t()], module()) :: [{pos_integer(), pos_integer() | nil}]
  def rank(results, strategy) do
    {valid, rest} = Enum.split_with(results, &(&1.result_status == :complete))
    {invalid, _incomplete} = Enum.split_with(rest, &(&1.result_status in [:dnf, :dns]))

    {ranked_valid, next} = assign(Enum.sort_by(valid, &strategy.ranking_key(&1)), 1, strategy)

    {ranked_invalid, _next} =
      assign(Enum.sort_by(invalid, &strategy.ranking_key(&1)), next, strategy)

    ranked = Map.new(ranked_valid ++ ranked_invalid)

    Enum.map(results, fn result -> {result.id, Map.get(ranked, result.id)} end)
  end

  defp assign(results, pos, strategy)
  defp assign([], pos, _strategy), do: {[], pos}

  defp assign([first | rest], pos, strategy) do
    key = strategy.ranking_key(first)
    {tied, remaining} = Enum.split_while(rest, &(strategy.ranking_key(&1) == key))
    group = [first | tied]

    {more, final} = assign(remaining, pos + length(group), strategy)
    {Enum.map(group, &{&1.id, pos}) ++ more, final}
  end
end
