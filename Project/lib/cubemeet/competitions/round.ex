defmodule CubeMeet.Competitions.Round do
  @moduledoc """
  A round of a competition discipline.
  """

  use Ecto.Schema

  @type t :: %__MODULE__{}

  schema "rounds" do
    field :number, :integer
    field :name, :string

    field :status, Ecto.Enum,
      values: [:scheduled, :active, :closed],
      default: :scheduled

    field :format, Ecto.Enum, values: [:average_of_five, :best_of_three, :mean_of_three]
    field :attempt_count, :integer
    field :scheduled_start, :utc_datetime

    belongs_to :competition_discipline, CubeMeet.Competitions.CompetitionDiscipline
    belongs_to :competition, CubeMeet.Competitions.Competition

    timestamps(type: :utc_datetime)
  end

  @doc "Attempt count demanded by the round format."
  def attempt_count_for(:average_of_five), do: 5
  def attempt_count_for(:best_of_three), do: 3
  def attempt_count_for(:mean_of_three), do: 3

  @spec can_record?(t()) :: boolean()
  def can_record?(%__MODULE__{status: :active}), do: true
  def can_record?(%__MODULE__{}), do: false

  @spec scheduled?(t()) :: boolean()
  def scheduled?(%__MODULE__{status: :scheduled}), do: true
  def scheduled?(%__MODULE__{}), do: false

  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{status: :active}), do: true
  def active?(%__MODULE__{}), do: false

  @spec closed?(t()) :: boolean()
  def closed?(%__MODULE__{status: :closed}), do: true
  def closed?(%__MODULE__{}), do: false
end
