defmodule CubeMeet.Competitions.Discipline do
  @moduledoc """
  Catalog discipline.
  """

  use Ecto.Schema

  import Ecto.Changeset

  schema "disciplines" do
    field :name, :string
    field :puzzle_type, :string
    field :scoring_method, Ecto.Enum, values: [:average_of_five, :best_of_three, :mean_of_three]

    timestamps(type: :utc_datetime)
  end

  def changeset(discipline, attrs) do
    discipline
    |> cast(attrs, [:name, :puzzle_type, :scoring_method])
    |> validate_required([:name, :puzzle_type, :scoring_method])
    |> unique_constraint(:name)
  end
end
