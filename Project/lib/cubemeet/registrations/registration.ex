defmodule CubeMeet.Registrations.Registration do
  @moduledoc """
  A competitor's registration for one competition.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{}

  schema "registrations" do
    field :submitted_at, :utc_datetime

    field :status, Ecto.Enum,
      values: [:pending, :approved, :rejected, :cancelled],
      default: :pending

    field :rejection_reason, :string
    field :decided_at, :utc_datetime

    belongs_to :competition, CubeMeet.Competitions.Competition
    belongs_to :user, CubeMeet.Accounts.User

    timestamps(type: :utc_datetime)
  end

  @doc "Pure transition pending → approved, stamping the decision time."
  @spec approve_changeset(t(), DateTime.t()) :: Ecto.Changeset.t()
  def approve_changeset(%__MODULE__{status: :pending} = registration, decided_at),
    do: change(registration, status: :approved, decided_at: decided_at)

  def approve_changeset(%__MODULE__{} = registration, _decided_at),
    do: invalid_transition(registration)

  @doc """
  Pure transition pending → rejected; the reason is mandatory and may not be
  blank.
  """
  @spec reject_changeset(t(), term(), DateTime.t()) :: Ecto.Changeset.t()
  def reject_changeset(%__MODULE__{status: :pending} = registration, reason, decided_at) do
    registration
    |> cast(%{rejection_reason: reason}, [:rejection_reason])
    |> validate_required([:rejection_reason])
    |> validate_reason_not_blank()
    |> change(status: :rejected, decided_at: decided_at)
  end

  def reject_changeset(%__MODULE__{} = registration, _reason, _decided_at),
    do: invalid_transition(registration)

  @doc """
  Pure transition pending/approved → cancelled, allowed only while the
  competition is published and `now` is inside the registration period.
  """
  @spec cancel_changeset(t(), CubeMeet.Competitions.Competition.t(), DateTime.t()) ::
          Ecto.Changeset.t()
  def cancel_changeset(%__MODULE__{status: status} = registration, competition, now)
      when status in [:pending, :approved] do
    if CubeMeet.Competitions.Competition.registration_open?(competition, now) do
      change(registration, status: :cancelled)
    else
      registration |> change() |> add_error(:status, "registration period is closed")
    end
  end

  def cancel_changeset(%__MODULE__{} = registration, _competition, _now),
    do: invalid_transition(registration)

  defp validate_reason_not_blank(changeset) do
    validate_change(changeset, :rejection_reason, fn _field, value ->
      if is_binary(value) and String.trim(value) == "",
        do: [rejection_reason: "can't be blank"],
        else: []
    end)
  end

  defp invalid_transition(%__MODULE__{status: status} = registration) do
    registration |> change() |> add_error(:status, "invalid transition from #{status}")
  end
end
