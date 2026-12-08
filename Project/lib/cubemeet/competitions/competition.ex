defmodule CubeMeet.Competitions.Competition do
  @moduledoc """
  A speedcubing competition owned by exactly one organizer.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{}

  schema "competitions" do
    field :name, :string
    field :location, :string
    field :starts_at, :utc_datetime
    field :ends_at, :utc_datetime
    field :registration_deadline, :utc_datetime
    field :capacity, :integer

    field :status, Ecto.Enum,
      values: [:draft, :published, :running, :closed],
      default: :draft

    field :data_version, :integer, default: 1
    field :published_at, :utc_datetime
    field :results_published_at, :utc_datetime

    belongs_to :organizer, CubeMeet.Accounts.User

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for draft creation/edit.
  """
  def draft_changeset(competition, attrs) do
    competition
    |> cast(attrs, [
      :name,
      :location,
      :starts_at,
      :ends_at,
      :registration_deadline,
      :capacity
    ])
    |> validate_required([:name, :location, :capacity])
    |> validate_number(:capacity, greater_than: 0)
    |> validate_dates()
  end

  defp validate_dates(changeset) do
    starts_at = get_field(changeset, :starts_at)
    ends_at = get_field(changeset, :ends_at)
    deadline = get_field(changeset, :registration_deadline)

    changeset
    |> validate_strictly_before(starts_at, ends_at, "starts_at must precede ends_at")
    |> validate_not_after(
      deadline,
      starts_at,
      "registration_deadline must not be after starts_at"
    )
  end

  # Strict ordering: starts_at < ends_at, equality rejected.
  defp validate_strictly_before(changeset, before, after_, _message)
       when is_nil(before) or is_nil(after_),
       do: changeset

  defp validate_strictly_before(changeset, before, after_, message) do
    if DateTime.compare(before, after_) == :lt do
      changeset
    else
      add_error(changeset, :starts_at, message)
    end
  end

  # Inclusive ordering: registration_deadline <= starts_at
  defp validate_not_after(changeset, value, limit, _message)
       when is_nil(value) or is_nil(limit),
       do: changeset

  defp validate_not_after(changeset, value, limit, message) do
    if DateTime.compare(value, limit) == :gt do
      add_error(changeset, :registration_deadline, message)
    else
      changeset
    end
  end

  @doc "Pure state check: the competition is still a draft."
  @spec draft?(t()) :: boolean()
  def draft?(%__MODULE__{status: :draft}), do: true
  def draft?(%__MODULE__{}), do: false

  @doc """
  Changeset for the one-way draft → published transition (UC01).
  """
  @spec publish_changeset(t(), non_neg_integer()) :: Ecto.Changeset.t()
  def publish_changeset(competition, discipline_count) do
    competition
    |> change()
    |> validate_inclusion(:status, [:draft], message: "competition is not a draft")
    |> validate_required([
      :name,
      :location,
      :capacity,
      :starts_at,
      :ends_at,
      :registration_deadline
    ])
    |> validate_number(:capacity, greater_than: 0)
    |> validate_dates()
    |> validate_disciplines(discipline_count)
  end

  defp validate_disciplines(changeset, count) when count >= 1, do: changeset

  defp validate_disciplines(changeset, _count) do
    add_error(changeset, :discipline_ids, "at least one discipline is required")
  end

  @doc """
  Pure state check: registration is open — the competition is published and
  `now` is still within the registration period.
  """
  @spec registration_open?(t(), DateTime.t()) :: boolean()
  def registration_open?(%__MODULE__{status: :published, registration_deadline: deadline}, now)
      when not is_nil(deadline) do
    DateTime.compare(now, deadline) != :gt
  end

  def registration_open?(%__MODULE__{}, _now), do: false

  @doc "Pure capacity accounting: capacity minus approved registrations."
  @spec free_capacity(t(), non_neg_integer()) :: non_neg_integer()
  def free_capacity(%__MODULE__{capacity: capacity}, approved_count),
    do: max(capacity - approved_count, 0)
end
