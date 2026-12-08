defmodule CubeMeet.Results do
  @moduledoc """
  Public results interface
  """

  alias CubeMeet.Accounts
  alias CubeMeet.Accounts.User
  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Infrastructure.ResultsCache

  alias CubeMeet.Results.{
    Attempt,
    AttemptQuery,
    Export,
    PublicQuery,
    PublicationService,
    ResultService,
    RoundResultQuery
  }

  alias CubeMeet.Repo

  @doc """
  Records one attempt (UC04)
  """
  @spec record_attempt(User.t() | pos_integer(), pos_integer(), map()) ::
          {:ok, Attempt.t()}
          | {:error,
             :not_found
             | :invalid_actor
             | :not_recorder
             | :round_not_active
             | :competition_not_running
             | :participation_not_approved
             | :attempt_exists}
  def record_attempt(actor, round_result_id, attrs),
    do: ResultService.record(actor, round_result_id, attrs)

  @doc """
  Corrects an existing attempt (UC09).
  """
  @spec correct_attempt(User.t() | pos_integer(), pos_integer(), map(), term()) ::
          {:ok, Attempt.t()}
          | {:error,
             :not_found
             | :invalid_actor
             | :not_recorder
             | :round_not_active
             | :competition_not_running
             | :participation_not_approved
             | :invalid_reason}
  def correct_attempt(actor, attempt_id, attrs, reason),
    do: ResultService.correct(actor, attempt_id, attrs, reason)

  @doc """
  UC05: consistent publication preview
  """
  @spec prepare_publication(User.t() | pos_integer(), pos_integer()) ::
          {:ok, map()}
          | {:error,
             :not_found
             | :invalid_actor
             | :forbidden
             | :competition_not_open
             | :competition_closed}
  def prepare_publication(actor, competition_id),
    do: PublicationService.prepare(actor, competition_id)

  @doc """
  UC05: confirms final publication
  """
  @spec confirm_publication(User.t() | pos_integer(), pos_integer(), term()) ::
          {:ok, Competition.t()}
          | {:error,
             :not_found
             | :invalid_actor
             | :invalid_version
             | :stale_version
             | :forbidden
             | :competition_not_open
             | :competition_closed
             | :round_incomplete}
  def confirm_publication(actor, competition_id, expected_version),
    do: PublicationService.confirm(actor, competition_id, expected_version)

  @doc """
  Provisional or final leaderboard of one round.
  """
  @spec round_leaderboard(pos_integer()) ::
          {:ok, map()} | {:error, :not_found}
  def round_leaderboard(round_id) do
    with {:ok, round} <- PublicQuery.visible_round(round_id) do
      ResultsCache.fetch(
        "results:round:#{round.id}:",
        fn -> PublicQuery.round_version(round.id) end,
        fn -> PublicQuery.round_snapshot(round.id) end
      )
    end
  end

  @doc """
  All disciplines and rounds of one public competition with their
  leaderboards
  """
  @spec competition_results(pos_integer()) :: {:ok, map()} | {:error, :not_found}
  def competition_results(competition_id) do
    with {:ok, _competition} <- PublicQuery.visible_competition(competition_id) do
      ResultsCache.fetch(
        "results:competition:#{competition_id}:",
        fn -> PublicQuery.competition_version(competition_id) end,
        fn -> PublicQuery.competition_snapshot(competition_id) end
      )
    end
  end

  @doc """
  A competitor's result history across all public competitions
  """
  @spec user_results(User.t() | pos_integer()) ::
          {:ok, [map()]} | {:error, :invalid_actor | :not_found}
  def user_results(actor) do
    with {:ok, user} <- Accounts.get_actor(actor) do
      {:ok, PublicQuery.user_results(user.id)}
    end
  end

  @doc """
  Round results
  """
  @spec round_results(pos_integer()) :: {:ok, map()} | {:error, :not_found}
  def round_results(round_id) do
    with {:ok, round} <- PublicQuery.visible_round(round_id) do
      Repo.transaction(
        fn ->
          competition = Repo.get!(Competition, round.competition_id)

          results =
            RoundResultQuery.for_round_with_user(round.id)
            |> Repo.all()
            |> Enum.map(fn %{result: result, user_id: user_id, user_name: user_name} ->
              attempts =
                result.id
                |> RoundResultQuery.attempts_for()
                |> Repo.all()
                |> Enum.map(fn attempt ->
                  %{
                    attempt_id: attempt.id,
                    attempt_number: attempt.attempt_number,
                    time_cs: attempt.time_cs,
                    penalty_seconds: attempt.penalty_seconds,
                    status: attempt.status
                  }
                end)

              %{
                round_result_id: result.id,
                user_id: user_id,
                user_name: user_name,
                result_status: result.result_status,
                ranking: result.ranking,
                best_time_cs: result.best_time_cs,
                average_time_cs: result.average_time_cs,
                attempts: attempts
              }
            end)

          %{
            round_id: round.id,
            competition_id: competition.id,
            version: competition.data_version,
            final: competition.status == :closed,
            results: results
          }
        end,
        mode: :deferred
      )
    end
  end

  @doc """
  Authorized audit history
  """
  @spec attempt_history(User.t() | pos_integer(), pos_integer()) ::
          {:ok, map()} | {:error, :invalid_actor | :not_found | :forbidden}
  def attempt_history(actor, attempt_id) do
    with {:ok, user} <- Accounts.get_actor(actor),
         {:ok, context} <- fetch_attempt_context(attempt_id),
         :ok <- authorize_history(context, user.id) do
      changes =
        attempt_id
        |> AttemptQuery.changes_for()
        |> Repo.all()

      {:ok, %{attempt: context.attempt, changes: changes}}
    end
  end

  defp fetch_attempt_context(attempt_id) do
    case AttemptQuery.attempt_context(attempt_id) do
      nil -> {:error, :not_found}
      context -> {:ok, context}
    end
  end

  defp authorize_history(%{owner_id: owner_id, round_id: round_id}, user_id) do
    if owner_id == user_id or AttemptQuery.active_recorder?(round_id, user_id),
      do: :ok,
      else: {:error, :forbidden}
  end

  @doc """
  Saves the final results of one CLOSED competition as a JSON file
  """
  @spec export_final_results(User.t() | pos_integer(), pos_integer()) ::
          {:ok, %{filename: String.t(), path: String.t(), data_version: pos_integer()}}
          | {:error,
             :not_found
             | :invalid_actor
             | :forbidden
             | :competition_not_closed
             | {:storage, term()}}
  def export_final_results(actor, competition_id) do
    with {:ok, user} <- Accounts.get_actor(actor),
         {:ok, competition} <- owned_closed(competition_id, user.id) do
      Export.write(competition)
    end
  end

  @doc """
  A saved final-results export for download
  """
  @spec saved_export(pos_integer()) ::
          {:ok, %{filename: String.t(), path: String.t(), data_version: pos_integer()}}
          | {:error, :not_found}
  def saved_export(competition_id) when is_integer(competition_id) and competition_id > 0 do
    with {:ok, %Competition{status: :closed} = competition} <-
           visible_closed(competition_id) do
      filename = Export.filename(competition.id, competition.data_version)
      path = Path.join(Export.dir(), filename)

      if File.exists?(path),
        do: {:ok, %{path: path, filename: filename, data_version: competition.data_version}},
        else: {:error, :not_found}
    end
  end

  def saved_export(_other), do: {:error, :not_found}

  defp visible_closed(competition_id) do
    case PublicQuery.visible_competition(competition_id) do
      {:ok, %Competition{status: :closed} = competition} -> {:ok, competition}
      _ -> {:error, :not_found}
    end
  end

  defp owned_closed(competition_id, actor_id) do
    case Repo.get(Competition, competition_id) do
      nil -> {:error, :not_found}
      %Competition{organizer_id: ^actor_id, status: :closed} = competition -> {:ok, competition}
      %Competition{organizer_id: ^actor_id} -> {:error, :competition_not_closed}
      %Competition{} -> {:error, :forbidden}
    end
  end
end
