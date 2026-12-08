defmodule CubeMeet.Competitions.RecorderAssignment do
  @moduledoc """
  Recorder authorization for a round.
  """

  use Ecto.Schema

  schema "recorder_assignments" do
    field :assigned_at, :utc_datetime
    field :is_active, :boolean, default: true

    belongs_to :round, CubeMeet.Competitions.Round
    belongs_to :user, CubeMeet.Accounts.User

    timestamps(type: :utc_datetime)
  end
end
