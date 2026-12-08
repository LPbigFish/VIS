defmodule CubeMeet.Registrations.DisciplineParticipation do
  @moduledoc """
  A registration's participation in one competition discipline.
  """

  use Ecto.Schema

  schema "discipline_participations" do
    belongs_to :registration, CubeMeet.Registrations.Registration
    belongs_to :competition_discipline, CubeMeet.Competitions.CompetitionDiscipline
    belongs_to :competition, CubeMeet.Competitions.Competition

    timestamps(type: :utc_datetime)
  end
end
