defmodule CubeMeet.Registrations.RegistrationService do
  @moduledoc """
  Transactional registration use-cases (UC02/UC03/UC07)
  """

  import Ecto.Query

  alias CubeMeet.Accounts
  alias CubeMeet.Accounts.User
  alias CubeMeet.Competitions
  alias CubeMeet.Competitions.{Competition, CompetitionQuery}
  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Registrations.{DisciplineParticipation, Registration, RegistrationQuery}
  alias CubeMeet.Repo

  @capacity_reason "Kapacita soutěže je již naplněná"

  @doc """
  UC02: atomically creates a pending registration
  """
  @spec submit(User.t() | pos_integer(), pos_integer(), list()) ::
          {:ok, Registration.t()}
          | {:error,
             :not_found
             | :registration_closed
             | :duplicate_registration
             | :invalid_disciplines
             | :invalid_actor
             | :competition_full}
  def submit(actor, competition_id, discipline_ids) do
    ids = normalize_ids(discipline_ids)

    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, competition} <- fetch_open_published(competition_id),
           :ok <- validate_selection(competition.id, ids),
           :ok <- ensure_free_capacity(competition),
           :ok <- ensure_no_registration(competition.id, actor.id) do
        insert_registration(competition, actor, ids)
      end
    end)
    |> notify_registration(:registration_submitted)
  end

  @doc """
  UC03: owner-only decision on a pending registration
  """
  @spec approve(User.t() | pos_integer(), pos_integer()) ::
          {:ok, Registration.t()}
          | {:error, Ecto.Changeset.t()}
          | {:error, :not_found | :forbidden | :invalid_actor}
  def approve(actor, registration_id) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, registration, competition} <- fetch_for_decision(actor, registration_id) do
        decide(registration, competition)
      end
    end)
    |> notify_registration(:registration_decided)
  end

  @doc "UC03: owner-only rejection of a pending registration with mandatory reason."
  @spec reject(User.t() | pos_integer(), pos_integer(), term()) ::
          {:ok, Registration.t()}
          | {:error, Ecto.Changeset.t()}
          | {:error, :not_found | :forbidden | :invalid_actor}
  def reject(actor, registration_id, reason) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, registration, competition} <- fetch_for_decision(actor, registration_id),
           {:ok, decided} <-
             registration
             |> Registration.reject_changeset(reason, DateTime.utc_now(:second))
             |> Repo.update() do
        finish_decision(decided, competition)
      end
    end)
    |> notify_registration(:registration_decided)
  end

  @doc """
  UC07: the registration's own owner cancels it (pending/approved).
  """
  @spec cancel(User.t() | pos_integer(), pos_integer()) ::
          {:ok, Registration.t()}
          | {:error, Ecto.Changeset.t()}
          | {:error, :not_found | :forbidden | :invalid_actor}
  def cancel(actor, registration_id) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, registration, competition} <- fetch_own(actor, registration_id),
           {:ok, cancelled} <-
             registration
             |> Registration.cancel_changeset(competition, DateTime.utc_now(:second))
             |> Repo.update() do
        finish_decision(cancelled, competition)
      end
    end)
    |> notify_registration(:registration_cancelled)
  end

  defp normalize_ids(ids) when is_list(ids), do: Enum.uniq(ids)
  defp normalize_ids(_ids), do: :invalid

  defp fetch_open_published(competition_id) do
    case Repo.get(Competition, competition_id) do
      nil ->
        {:error, :not_found}

      %Competition{status: :draft} ->
        {:error, :not_found}

      competition ->
        if Competition.registration_open?(competition, DateTime.utc_now(:second)),
          do: {:ok, competition},
          else: {:error, :registration_closed}
    end
  end

  defp validate_selection(_competition_id, :invalid), do: {:error, :invalid_disciplines}

  defp validate_selection(competition_id, ids) do
    offered =
      CompetitionQuery.offered(competition_id) |> Repo.all() |> MapSet.new(& &1.id)

    if ids != [] and Enum.all?(ids, &MapSet.member?(offered, &1)),
      do: :ok,
      else: {:error, :invalid_disciplines}
  end

  # Fresh DB count, computed inside the transaction — no cache anywhere.
  defp ensure_free_capacity(competition) do
    if free_capacity(competition) > 0, do: :ok, else: {:error, :competition_full}
  end

  defp free_capacity(competition) do
    approved = Repo.one(RegistrationQuery.approved_count(competition.id))
    Competition.free_capacity(competition, approved)
  end

  defp ensure_no_registration(competition_id, user_id) do
    if Repo.exists?(
         from(r in Registration,
           where: r.competition_id == ^competition_id and r.user_id == ^user_id
         )
       ),
       do: {:error, :duplicate_registration},
       else: :ok
  end

  defp insert_registration(competition, actor, ids) do
    now = DateTime.utc_now(:second)

    with {:ok, registration} <-
           Repo.insert(%Registration{
             competition_id: competition.id,
             user_id: actor.id,
             submitted_at: now,
             status: :pending
           }),
         {:ok, _participations} <- insert_participations(registration, competition, ids) do
      finish_decision(registration, competition)
    end
  end

  defp insert_participations(registration, competition, ids) do
    ids
    |> Enum.reduce_while({:ok, []}, fn competition_discipline_id, acc ->
      case Repo.insert(%DisciplineParticipation{
             registration_id: registration.id,
             competition_discipline_id: competition_discipline_id,
             competition_id: competition.id
           }) do
        {:ok, participation} -> {:cont, {:ok, [participation | elem(acc, 1)]}}
        error -> {:halt, error}
      end
    end)
  end

  defp fetch_for_decision(actor, registration_id) do
    case Repo.get(Registration, registration_id) do
      nil ->
        {:error, :not_found}

      registration ->
        case Repo.get!(Competition, registration.competition_id) do
          %Competition{organizer_id: organizer_id} = competition
          when organizer_id == actor.id ->
            {:ok, registration, competition}

          %Competition{} ->
            {:error, :forbidden}
        end
    end
  end

  defp fetch_own(actor, registration_id) do
    case Repo.get(Registration, registration_id) do
      nil ->
        {:error, :not_found}

      %Registration{user_id: user_id} = registration when user_id == actor.id ->
        {:ok, registration, Repo.get!(Competition, registration.competition_id)}

      %Registration{} ->
        {:error, :forbidden}
    end
  end

  defp decide(registration, competition) do
    now = DateTime.utc_now(:second)

    changeset =
      if free_capacity(competition) > 0,
        do: Registration.approve_changeset(registration, now),
        else: Registration.reject_changeset(registration, @capacity_reason, now)

    with {:ok, decided} <- Repo.update(changeset) do
      finish_decision(decided, competition)
    end
  end

  defp finish_decision(registration, competition) do
    version = Competitions.bump_data_version(competition.id)
    {:ok, {registration, version}}
  end

  defp notify_registration({:ok, {registration, version}}, event) do
    data = %{
      competition_id: registration.competition_id,
      registration_id: registration.id,
      user_id: registration.user_id,
      status: registration.status,
      data_version: version
    }

    Events.broadcast(Events.competition_topic(registration.competition_id), event, data)
    Events.broadcast(Events.user_topic(registration.user_id), event, data)
    {:ok, registration}
  end

  defp notify_registration({:error, _} = error, _event), do: error
end
