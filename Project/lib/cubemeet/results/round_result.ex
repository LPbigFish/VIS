defmodule CubeMeet.Results.RoundResult do
  @moduledoc """
  Result of one participation in one round
  """

  use Ecto.Schema

  @type t :: %__MODULE__{}

  alias CubeMeet.Results.RankingStrategy

  schema "round_results" do
    field :best_time_cs, :integer
    field :average_time_cs, :integer
    field :ranking, :integer

    field :result_status, Ecto.Enum,
      values: [:pending, :in_progress, :complete, :dnf, :dns],
      default: :pending

    field :calculation_version, :integer, default: 1

    belongs_to :discipline_participation, CubeMeet.Registrations.DisciplineParticipation
    belongs_to :round, CubeMeet.Competitions.Round
    belongs_to :competition_discipline, CubeMeet.Competitions.CompetitionDiscipline

    timestamps(type: :utc_datetime)
  end

  @doc """
  Pure recalculation.
  """
  @spec recalculate(t(), [CubeMeet.Results.Attempt.t()], module()) :: {:ok, t()}
  def recalculate(%__MODULE__{} = result, attempts, strategy) do
    case strategy.calculate(attempts) do
      {:ok, %{best_time: best, average: average, result_status: status}} ->
        {:ok, %{result | best_time_cs: best, average_time_cs: average, result_status: status}}

      {:error, :incomplete} ->
        {:ok,
         %{
           result
           | best_time_cs: RankingStrategy.best_single_time(attempts),
             average_time_cs: nil,
             result_status: if(attempts == [], do: :pending, else: :in_progress)
         }}
    end
  end
end
