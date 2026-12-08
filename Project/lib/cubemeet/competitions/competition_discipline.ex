defmodule CubeMeet.Competitions.CompetitionDiscipline do
  @moduledoc """
  Binding between a competition and a catalog discipline.
  """

  use Ecto.Schema

  schema "competition_disciplines" do
    belongs_to :competition, CubeMeet.Competitions.Competition
    belongs_to :discipline, CubeMeet.Competitions.Discipline

    timestamps(type: :utc_datetime)
  end
end
