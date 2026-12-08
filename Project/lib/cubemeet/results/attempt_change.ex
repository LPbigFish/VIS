defmodule CubeMeet.Results.AttemptChange do
  @moduledoc """
  Append-only audit entry for attempt creation and correction.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{}

  schema "attempt_changes" do
    field :changed_at, :utc_datetime
    field :change_type, Ecto.Enum, values: [:created, :corrected]
    field :reason, :string
    field :previous_values, :map
    field :new_values, :map

    belongs_to :attempt, CubeMeet.Results.Attempt
    belongs_to :user, CubeMeet.Accounts.User
  end

  @doc """
  Changeset for an audit entry.
  """
  def audit_changeset(change, attrs) do
    change
    |> cast(attrs, [:change_type, :reason, :previous_values, :new_values])
    |> validate_required([:change_type, :changed_at])
    |> validate_reason()
  end

  defp validate_reason(changeset) do
    case get_field(changeset, :change_type) do
      :corrected ->
        reason = get_field(changeset, :reason)

        if is_binary(reason) and String.trim(reason) != "" do
          changeset
        else
          add_error(changeset, :reason, "can't be blank")
        end

      _other ->
        changeset
    end
  end
end
