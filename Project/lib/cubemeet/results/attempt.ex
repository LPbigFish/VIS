defmodule CubeMeet.Results.Attempt do
  @moduledoc """
  A single recorded attempt
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{}

  schema "attempts" do
    field :attempt_number, :integer
    field :time_cs, :integer
    field :penalty_seconds, :integer, default: 0
    field :status, Ecto.Enum, values: [:ok, :dnf, :dns]

    belongs_to :round_result, CubeMeet.Results.RoundResult

    timestamps(type: :utc_datetime)
  end

  @penalties [0, 2]
  @record_fields [:attempt_number, :time_cs, :penalty_seconds, :status]
  @correction_fields [:time_cs, :penalty_seconds, :status]

  @doc """
  Changeset enforcing field validity at the application boundary; the same
  rules are re-enforced by database CHECK constraints.
  """
  def changeset(attempt, attrs) do
    attempt
    |> cast(attrs, [:round_result_id, :attempt_number, :time_cs, :penalty_seconds, :status])
    |> validate_required([:round_result_id, :attempt_number, :status])
    |> validate_number(:attempt_number, greater_than: 0)
    |> validate_inclusion(:penalty_seconds, @penalties)
    |> validate_number(:time_cs, greater_than: 0)
    |> validate_status_times()
  end

  @doc """
  Changeset for recording a new attempt: `attempt_number` is bounded by the
  round's `attempt_count` (UC04 step 6; the database trigger re-enforces it).
  """
  @spec recording_changeset(t(), map(), pos_integer()) :: Ecto.Changeset.t()
  def recording_changeset(attempt, attrs, attempt_count) do
    attempt
    |> cast(attrs, @record_fields)
    |> validate_required([:attempt_number, :status])
    |> validate_number(:attempt_number, greater_than: 0)
    |> validate_number(:attempt_number, less_than_or_equal_to: attempt_count)
    |> common_field_validation()
  end

  @doc """
  Changeset for correcting an existing attempt (UC09): only time, penalty
  and status are mutable — `attempt_number` and the attempt's identity are
  never castable from caller attrs.
  """
  @spec correction_changeset(t(), map()) :: Ecto.Changeset.t()
  def correction_changeset(attempt, attrs) do
    attempt
    |> cast(attrs, @correction_fields)
    |> validate_required([:status])
    |> common_field_validation()
  end

  defp common_field_validation(changeset) do
    changeset
    |> validate_inclusion(:penalty_seconds, @penalties)
    |> validate_number(:time_cs, greater_than: 0)
    |> validate_status_times()
  end

  defp validate_status_times(changeset) do
    case get_field(changeset, :status) do
      :ok ->
        validate_required(changeset, [:time_cs])

      :dns ->
        put_change(changeset, :time_cs, nil)

      _other ->
        changeset
    end
  end

  @doc "Effective time of a valid attempt: measured time plus penalty."
  def effective_time(%__MODULE__{status: :ok, time_cs: time_cs, penalty_seconds: penalty})
      when is_integer(time_cs),
      do: time_cs + penalty * 100

  def effective_time(%__MODULE__{status: status}) when status in [:dnf, :dns], do: :invalid
end
