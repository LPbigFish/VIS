defmodule CubeMeet.Results.ResultService do
  @moduledoc """
  Transactional attempt recording and correction.
  """

  import Ecto.Changeset
  import Ecto.Query

  alias CubeMeet.Accounts
  alias CubeMeet.Accounts.User
  alias CubeMeet.Competitions
  alias CubeMeet.Competitions.{Competition, RecorderAssignment, Round}
  alias CubeMeet.Infrastructure.{Events, ResultsCache}
  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}

  alias CubeMeet.Results.{
    Attempt,
    AttemptChange,
    RankingStrategy,
    RoundPersistence,
    RoundResult
  }

  alias CubeMeet.Repo

  @doc """
  UC04: records one attempt for an expected participant.
  """
  @spec record(User.t() | pos_integer(), pos_integer(), map()) ::
          {:ok, Attempt.t()}
          | {:error,
             :not_found
             | :invalid_actor
             | :not_recorder
             | :round_not_active
             | :competition_not_running
             | :participation_not_approved
             | :attempt_exists}
  def record(actor, round_result_id, attrs) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, context} <- load_result_context(round_result_id),
           :ok <- authorize_recorder(actor, context),
           :ok <- ensure_recording_state(context),
           :ok <- ensure_approved_participation(context),
           {:ok, attempt} <-
             insert_new(
               %Attempt{round_result_id: context.round_result.id},
               attrs,
               context.round.attempt_count
             ),
           {:ok, _audit} <-
             insert_audit(attempt, actor, :created, nil, audit_values(attempt), nil) do
        {:ok, {round_result, version}} = recalculate_and_rank(context)
        {:ok, {attempt, round_result, context, version}}
      end
    end)
    |> notify_attempt(:attempt_recorded)
  end

  @doc """
  UC09: corrects an existing attempt in place.
  """
  @spec correct(User.t() | pos_integer(), pos_integer(), map(), term()) ::
          {:ok, Attempt.t()}
          | {:error,
             :not_found
             | :invalid_actor
             | :not_recorder
             | :round_not_active
             | :competition_not_running
             | :participation_not_approved
             | :invalid_reason}
  def correct(actor, attempt_id, attrs, reason) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, context} <- load_attempt_context(attempt_id),
           :ok <- authorize_recorder(actor, context),
           :ok <- ensure_recording_state(context),
           :ok <- ensure_approved_participation(context),
           :ok <- ensure_reason(reason),
           before = audit_values(context.attempt),
           {:ok, corrected} <- Repo.update(Attempt.correction_changeset(context.attempt, attrs)),
           {:ok, _audit} <-
             insert_audit(corrected, actor, :corrected, before, audit_values(corrected), reason) do
        context = %{context | round_result: Repo.reload!(context.round_result)}
        {:ok, {round_result, version}} = recalculate_and_rank(context)
        {:ok, {Repo.reload!(corrected), round_result, context, version}}
      end
    end)
    |> notify_attempt(:attempt_corrected)
  end

  defp load_result_context(round_result_id) do
    case Repo.get(RoundResult, round_result_id) do
      nil ->
        {:error, :not_found}

      round_result ->
        round = Repo.get!(Round, round_result.round_id)
        competition = Repo.get!(Competition, round.competition_id)

        {:ok, %{round_result: round_result, round: round, competition: competition}}
    end
  end

  defp load_attempt_context(attempt_id) do
    case Repo.get(Attempt, attempt_id) do
      nil ->
        {:error, :not_found}

      attempt ->
        with {:ok, context} <- load_result_context(attempt.round_result_id) do
          {:ok, Map.put(context, :attempt, attempt)}
        end
    end
  end

  defp authorize_recorder(actor, context) do
    active? =
      Repo.exists?(
        from(a in RecorderAssignment,
          where:
            a.round_id == ^context.round.id and a.user_id == ^actor.id and a.is_active == true
        )
      )

    if active?, do: :ok, else: {:error, :not_recorder}
  end

  defp ensure_recording_state(context) do
    cond do
      not Round.can_record?(context.round) -> {:error, :round_not_active}
      context.competition.status != :running -> {:error, :competition_not_running}
      true -> :ok
    end
  end

  defp ensure_approved_participation(context) do
    participation =
      Repo.get!(DisciplineParticipation, context.round_result.discipline_participation_id)

    registration = Repo.get!(Registration, participation.registration_id)

    if registration.status == :approved,
      do: :ok,
      else: {:error, :participation_not_approved}
  end

  # Duplicate check runs on the CAST attempt number (a string `"1"` normalizes
  # to 1 exactly like an integer 1 — no raw precheck to bypass), and only for
  # valid changesets: invalid numbers return validation errors, never crash.
  # The database UNIQUE index stays the final backstop.
  defp insert_new(attempt, attrs, attempt_count) do
    changeset = Attempt.recording_changeset(attempt, attrs, attempt_count)

    if changeset.valid? do
      number = get_field(changeset, :attempt_number)

      if Repo.exists?(
           from(a in Attempt,
             where: a.round_result_id == ^attempt.round_result_id and a.attempt_number == ^number
           )
         ) do
        {:error, :attempt_exists}
      else
        Repo.insert(changeset)
      end
    else
      {:error, changeset}
    end
  end

  defp ensure_reason(reason) do
    if is_binary(reason) and String.trim(reason) != "",
      do: :ok,
      else: {:error, :invalid_reason}
  end

  defp audit_values(attempt) do
    %{
      "attempt_number" => attempt.attempt_number,
      "time_cs" => attempt.time_cs,
      "penalty_seconds" => attempt.penalty_seconds,
      "status" => attempt.status
    }
  end

  defp insert_audit(attempt, actor, change_type, previous, new_values, reason) do
    %AttemptChange{
      attempt_id: attempt.id,
      user_id: actor.id,
      changed_at: DateTime.utc_now(:second)
    }
    |> AttemptChange.audit_changeset(%{
      change_type: change_type,
      reason: reason,
      previous_values: previous,
      new_values: new_values
    })
    |> Repo.insert()
  end

  # Full recalculation
  defp recalculate_and_rank(context) do
    strategy = RankingStrategy.for_format(context.round.format)
    round_result = Repo.reload!(context.round_result)
    recalculated = RoundPersistence.recalculate_result(round_result, strategy)
    RoundPersistence.rank_round(context.round.id, strategy)

    version = Competitions.bump_data_version(context.competition.id)
    {:ok, {recalculated, version}}
  end

  defp notify_attempt({:ok, {attempt, round_result, context, version}}, event) do
    data = %{
      competition_id: context.competition.id,
      round_id: context.round.id,
      round_result_id: round_result.id,
      attempt_id: attempt.id,
      attempt_number: attempt.attempt_number,
      data_version: version
    }

    ResultsCache.invalidate_round(context.round.id)
    ResultsCache.invalidate_competition(context.competition.id)
    Events.broadcast_observer(event, data)
    Events.broadcast(Events.round_topic(context.round.id), event, data)

    Events.broadcast(Events.competition_topic(context.competition.id), :results_updated, %{
      competition_id: context.competition.id,
      round_id: context.round.id,
      data_version: version
    })

    {:ok, attempt}
  end

  defp notify_attempt({:error, _} = error, _event), do: error
end
