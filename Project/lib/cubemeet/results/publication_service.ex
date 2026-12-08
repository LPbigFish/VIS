defmodule CubeMeet.Results.PublicationService do
  @moduledoc """
  Final publication (UC05).

  `prepare/2` is a read-only snapshot

  `confirm/3` runs in one IMMEDIATE transaction
  """

  import Ecto.Changeset
  import Ecto.Query

  alias CubeMeet.Accounts
  alias CubeMeet.Accounts.User
  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Competitions.{CompetitionService, Round, RoundQuery}
  alias CubeMeet.Infrastructure.{Events, ResultsCache}

  alias CubeMeet.Results.{
    PublicationQuery,
    Ranking,
    RankingStrategy,
    RoundPersistence,
    RoundResult,
    RoundResultQuery
  }

  alias CubeMeet.Repo

  @doc "UC05: consistent publication preview; owner only, never writes."
  @spec prepare(User.t() | pos_integer(), pos_integer()) ::
          {:ok, map()}
          | {:error,
             :not_found
             | :invalid_actor
             | :forbidden
             | :competition_not_open
             | :competition_closed}
  def prepare(actor, competition_id) do
    with {:ok, actor} <- Accounts.get_actor(actor),
         {:ok, competition} <- owned_open(competition_id, actor.id) do
      Repo.transaction(
        fn ->
          competition = Repo.reload!(competition)
          rounds = PublicationQuery.rounds_with_discipline(competition.id)
          round_ids = Enum.map(rounds, & &1.id)

          unclosed_rounds = for round <- rounds, round.status != :closed, do: round.id

          missing_results =
            for round <- rounds,
                Repo.one(
                  RoundQuery.undecided_expected_results(round.id, round.competition_discipline_id)
                ) > 0,
                do: round.id

          missing_attempts = PublicationQuery.missing_attempt_entries(round_ids)

          missing_rounds = PublicationQuery.competition_disciplines_without_round(competition.id)

          results = Enum.map(rounds, &round_preview/1)

          %{
            competition_id: competition.id,
            data_version: competition.data_version,
            ready_to_publish:
              rounds != [] and missing_rounds == [] and unclosed_rounds == [] and
                missing_results == [] and missing_attempts == [],
            missing_rounds: missing_rounds,
            missing_attempts: missing_attempts,
            missing_results: missing_results,
            unclosed_rounds: unclosed_rounds,
            results: results
          }
        end,
        mode: :deferred
      )
    end
  end

  @doc "UC05: optimistic, all-or-nothing final publication; owner only."
  @spec confirm(User.t() | pos_integer(), pos_integer(), term()) ::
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
  def confirm(actor, competition_id, expected_version) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           :ok <- validate_expected_version(expected_version),
           {:ok, competition} <- owned_open(competition_id, actor.id),
           :ok <- ensure_version_current(competition, expected_version),
           :ok <- ensure_publishable(competition) do
        finalize_rankings(competition.id)

        {:ok, competition} =
          competition
          |> change(status: :closed, results_published_at: DateTime.utc_now(:second))
          |> Repo.update()

        version = CompetitionService.bump_data_version(competition.id)
        {:ok, {Repo.reload!(competition), version}}
      end
    end)
    |> finalize_side_effects()
  end

  defp owned_open(competition_id, actor_id) do
    case Repo.get(Competition, competition_id) do
      nil ->
        {:error, :not_found}

      competition ->
        cond do
          competition.organizer_id != actor_id -> {:error, :forbidden}
          competition.status == :draft -> {:error, :competition_not_open}
          competition.status == :closed -> {:error, :competition_closed}
          true -> {:ok, competition}
        end
    end
  end

  defp validate_expected_version(version) do
    if is_integer(version) and version > 0, do: :ok, else: {:error, :invalid_version}
  end

  defp ensure_version_current(competition, expected_version) do
    if competition.data_version == expected_version,
      do: :ok,
      else: {:error, :stale_version}
  end

  defp ensure_publishable(competition) do
    rounds = PublicationQuery.rounds_with_discipline(competition.id)

    publishable? =
      rounds != [] and
        PublicationQuery.competition_disciplines_without_round(competition.id) == [] and
        Enum.all?(rounds, fn round ->
          round.status == :closed and
            Repo.one(
              RoundQuery.undecided_expected_results(round.id, round.competition_discipline_id)
            ) == 0
        end) and PublicationQuery.missing_attempt_entries(Enum.map(rounds, & &1.id)) == []

    if publishable?, do: :ok, else: {:error, :round_incomplete}
  end

  # Final publication recomputes EVERY result
  defp finalize_rankings(competition_id) do
    competition_id
    |> PublicationQuery.rounds_with_discipline()
    |> Enum.each(&RoundPersistence.recompute_round/1)
  end

  # Read-only preview
  defp round_preview(round) do
    strategy = RankingStrategy.for_format(round.format)

    rows =
      RoundResultQuery.for_round(round.id)
      |> Repo.all()
      |> Enum.map(fn result ->
        attempts = RoundResultQuery.attempts_for(result.id) |> Repo.all()
        {:ok, recalculated} = RoundResult.recalculate(result, attempts, strategy)
        {result, recalculated}
      end)

    rankings = Map.new(Ranking.rank(Enum.map(rows, &elem(&1, 1)), strategy))

    entries =
      Enum.map(rows, fn {row, recalculated} ->
        %{
          round_result_id: row.id,
          ranking: Map.get(rankings, row.id),
          best_time_cs: recalculated.best_time_cs,
          average_time_cs: recalculated.average_time_cs,
          result_status: recalculated.result_status
        }
      end)

    %{round_id: round.id, format: round.format, status: round.status, entries: entries}
  end

  defp finalize_side_effects({:ok, {competition, version}}) do
    round_ids =
      Repo.all(from(r in Round, where: r.competition_id == ^competition.id, select: r.id))

    Enum.each(round_ids, &ResultsCache.invalidate_round/1)
    ResultsCache.invalidate_competition(competition.id)

    data = %{competition_id: competition.id, data_version: version}
    Events.broadcast(Events.observer_topic(), :competition_closed, data)
    Events.broadcast(Events.competition_topic(competition.id), :competition_closed, data)

    {:ok, competition}
  end

  defp finalize_side_effects({:error, _} = error), do: error
end
