defmodule CubeMeet.Competitions.RoundService do
  @moduledoc """
  Transactional round lifecycle and recorder assignments.
  """

  import Ecto.Changeset

  alias CubeMeet.Accounts
  alias CubeMeet.Accounts.User
  alias CubeMeet.Competitions.{Competition, RecorderAssignment, Round, RoundQuery}
  alias CubeMeet.Infrastructure.{Events, ResultsCache}
  alias CubeMeet.Results.RoundResult
  alias CubeMeet.Repo

  @doc """
  UC08: starts a scheduled round: every pending registration
  must already be decided, one `RoundResult` is created for each approved
  participant of the round's discipline.
  """
  @spec start(User.t() | pos_integer(), pos_integer()) ::
          {:ok, Round.t()}
          | {:error,
             :not_found
             | :forbidden
             | :invalid_actor
             | :round_not_scheduled
             | :competition_closed
             | :competition_not_open
             | :pending_registrations}
  def start(actor, round_id) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, round, competition} <- owned_round(actor, round_id),
           :ok <- ensure_scheduled(round, competition),
           :ok <- ensure_no_pending(competition.id) do
        {:ok, _results} = create_expected_results(round)
        {:ok, round} = Repo.update(change(round, status: :active))
        competition = ensure_running(competition)
        version = CubeMeet.Competitions.CompetitionService.bump_data_version(competition.id)
        {:ok, {round, version}}
      end
    end)
    |> notify_round(:round_started)
  end

  @doc """
  UC08: closes an active round.
  """
  @spec close(User.t() | pos_integer(), pos_integer()) ::
          {:ok, Round.t()}
          | {:error,
             :not_found
             | :forbidden
             | :invalid_actor
             | :round_not_active
             | :round_incomplete
             | :competition_closed}
  def close(actor, round_id) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, round, competition} <- owned_round(actor, round_id),
           :ok <- ensure_active(round, competition),
           :ok <- ensure_all_decided(round) do
        {:ok, round} = Repo.update(change(round, status: :closed))
        version = CubeMeet.Competitions.CompetitionService.bump_data_version(competition.id)
        {:ok, {round, version}}
      end
    end)
    |> notify_round(:round_closed)
  end

  @doc """
  Explicit owner reopen of a closed round before the competition is finally
  closed (UC09).
  """
  @spec reopen(User.t() | pos_integer(), pos_integer()) ::
          {:ok, Round.t()}
          | {:error,
             :not_found | :forbidden | :invalid_actor | :round_not_closed | :competition_closed}
  def reopen(actor, round_id) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, round, competition} <- owned_round(actor, round_id),
           :ok <- ensure_reopenable(round, competition) do
        {:ok, round} = Repo.update(change(round, status: :active))
        version = CubeMeet.Competitions.CompetitionService.bump_data_version(competition.id)
        {:ok, {round, version}}
      end
    end)
    |> notify_round(:round_reopened)
  end

  @doc """
  Owner-only recorder assignment.
  """
  @spec assign_recorder(User.t() | pos_integer(), pos_integer(), User.t() | pos_integer()) ::
          {:ok, RecorderAssignment.t()}
          | {:error, :not_found | :forbidden | :invalid_actor | :round_closed}
  def assign_recorder(actor, round_id, user_id) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, round, _competition} <- owned_round(actor, round_id),
           :ok <- ensure_assignable(round),
           {:ok, recorder} <- Accounts.get_actor(user_id) do
        case Repo.get_by(RecorderAssignment, round_id: round.id, user_id: recorder.id) do
          nil ->
            {:ok, _} =
              Repo.insert(%RecorderAssignment{
                round_id: round.id,
                user_id: recorder.id,
                assigned_at: DateTime.utc_now(:second),
                is_active: true
              })

          assignment ->
            {:ok, _} = Repo.update(change(assignment, is_active: true))
        end

        {:ok, Repo.get_by!(RecorderAssignment, round_id: round.id, user_id: recorder.id)}
      end
    end)
  end

  @doc "Owner-only revoke."
  @spec revoke_recorder(User.t() | pos_integer(), pos_integer(), User.t() | pos_integer()) ::
          {:ok, RecorderAssignment.t()}
          | {:error, :not_found | :forbidden | :invalid_actor}
  def revoke_recorder(actor, round_id, user_id) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, round, _competition} <- owned_round(actor, round_id),
           {:ok, recorder} <- Accounts.get_actor(user_id),
           %RecorderAssignment{} = assignment <-
             Repo.get_by(RecorderAssignment, round_id: round.id, user_id: recorder.id) do
        {:ok, assignment} = Repo.update(change(assignment, is_active: false))
        {:ok, assignment}
      else
        nil -> {:error, :not_found}
        error -> error
      end
    end)
  end

  defp owned_round(actor, round_id) do
    case Repo.get(Round, round_id) do
      nil ->
        {:error, :not_found}

      round ->
        competition = Repo.get!(Competition, round.competition_id)

        if competition.organizer_id == actor.id,
          do: {:ok, round, competition},
          else: {:error, :forbidden}
    end
  end

  defp ensure_scheduled(round, competition) do
    cond do
      not Round.scheduled?(round) -> {:error, :round_not_scheduled}
      competition.status == :closed -> {:error, :competition_closed}
      competition.status not in [:published, :running] -> {:error, :competition_not_open}
      true -> :ok
    end
  end

  defp ensure_active(round, competition) do
    cond do
      not Round.active?(round) -> {:error, :round_not_active}
      competition.status == :closed -> {:error, :competition_closed}
      true -> :ok
    end
  end

  defp ensure_reopenable(round, competition) do
    cond do
      not Round.closed?(round) -> {:error, :round_not_closed}
      competition.status == :closed -> {:error, :competition_closed}
      true -> :ok
    end
  end

  defp ensure_assignable(round) do
    if Round.closed?(round), do: {:error, :round_closed}, else: :ok
  end

  defp ensure_no_pending(competition_id) do
    if Repo.one(RoundQuery.pending_registration_count(competition_id)) == 0,
      do: :ok,
      else: {:error, :pending_registrations}
  end

  defp ensure_all_decided(round) do
    undecided =
      Repo.one(RoundQuery.undecided_expected_results(round.id, round.competition_discipline_id))

    if undecided == 0, do: :ok, else: {:error, :round_incomplete}
  end

  defp create_expected_results(round) do
    RoundQuery.approved_participations(round.competition_discipline_id)
    |> Repo.all()
    |> Enum.reduce_while({:ok, []}, fn participation, acc ->
      case Repo.insert(%RoundResult{
             discipline_participation_id: participation.id,
             round_id: round.id,
             competition_discipline_id: round.competition_discipline_id
           }) do
        {:ok, result} -> {:cont, {:ok, [result | elem(acc, 1)]}}
        error -> {:halt, error}
      end
    end)
  end

  # Starting any round closes registration by moving the competition to :running.
  defp ensure_running(%Competition{status: :published} = competition) do
    {:ok, competition} = Repo.update(change(competition, status: :running))
    competition
  end

  defp ensure_running(competition), do: competition

  defp notify_round({:ok, {round, version}}, event) do
    data = %{competition_id: round.competition_id, round_id: round.id, data_version: version}

    # After commit, invalidation first, then observer fan-out, then events.
    ResultsCache.invalidate_round(round.id)
    ResultsCache.invalidate_competition(round.competition_id)
    Events.broadcast_observer(event, data)
    Events.broadcast(Events.round_topic(round.id), event, data)
    Events.broadcast(Events.competition_topic(round.competition_id), event, data)
    {:ok, round}
  end

  defp notify_round({:error, _} = error, _event), do: error
end
