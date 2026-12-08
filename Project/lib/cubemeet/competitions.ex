defmodule CubeMeet.Competitions do
  @moduledoc """
  Public competition interface.
  """

  alias CubeMeet.Accounts

  alias CubeMeet.Competitions.{
    Competition,
    CompetitionQuery,
    CompetitionService,
    RoundQuery,
    RoundService
  }

  alias CubeMeet.Registrations.RegistrationQuery
  alias CubeMeet.Repo

  import Ecto.Query

  @public_statuses [:published, :running, :closed]
  @default_page_size 20
  @max_page_size 100

  @doc """
  Creates a competition draft.
  """
  @spec create_competition(Accounts.actor(), map()) ::
          {:ok, Competition.t()}
          | {:error, Ecto.Changeset.t()}
          | {:error, :forbidden | :invalid_actor | :not_found}
  def create_competition(actor, attrs), do: CompetitionService.create(actor, attrs)

  @doc "Edits a draft"
  @spec update_draft(Accounts.actor(), pos_integer(), map()) ::
          {:ok, Competition.t()}
          | {:error, Ecto.Changeset.t() | :not_found | :forbidden | :not_draft | :invalid_actor}
  def update_draft(actor, competition_id, attrs),
    do: CompetitionService.update_draft(actor, competition_id, attrs)

  @doc "Publishes a draft."
  @spec publish_competition(Accounts.actor(), pos_integer()) ::
          {:ok, Competition.t()}
          | {:error, Ecto.Changeset.t() | :not_found | :forbidden | :not_draft | :invalid_actor}
  def publish_competition(actor, competition_id),
    do: CompetitionService.publish(actor, competition_id)

  @doc """
  Lists public competitions.
  """
  @spec list_public_competitions(keyword()) ::
          {:ok, [%{competition: Competition.t(), free_capacity: non_neg_integer()}]}
          | {:error, :invalid_status}
  def list_public_competitions(opts \\ []) do
    status = opts[:status]

    with :ok <- validate_public_status(status) do
      limit = clamp_page_size(opts[:page_size])
      offset = max(opts[:offset] || (max(opts[:page] || 1, 1) - 1) * limit, 0)

      rows =
        CompetitionQuery.public_with_approved_count(status, limit, offset) |> Repo.all()

      {:ok,
       Enum.map(rows, fn {competition, approved} ->
         %{
           competition: competition,
           free_capacity: Competition.free_capacity(competition, approved)
         }
       end)}
    end
  end

  @doc """
  Public competition detail with offered disciplines and free capacity.
  """
  @spec get_public_competition(pos_integer()) ::
          {:ok,
           %{
             competition: Competition.t(),
             disciplines: [CubeMeet.Competitions.CompetitionDiscipline.t()],
             free_capacity: non_neg_integer()
           }}
          | {:error, :not_found}
  def get_public_competition(competition_id) do
    case Repo.get(Competition, competition_id) do
      %Competition{status: status} = competition when status != :draft ->
        approved = Repo.one(RegistrationQuery.approved_count(competition.id))

        disciplines =
          CompetitionQuery.offered(competition.id) |> Repo.all() |> Repo.preload(:discipline)

        {:ok,
         %{
           competition: competition,
           disciplines: disciplines,
           free_capacity: Competition.free_capacity(competition, approved)
         }}

      _ ->
        {:error, :not_found}
    end
  end

  @doc "Organizer's own drafts"
  @spec list_own_drafts(Accounts.actor()) ::
          {:ok, [Competition.t()]} | {:error, :invalid_actor | :not_found}
  def list_own_drafts(actor) do
    with {:ok, user} <- Accounts.get_actor(actor) do
      {:ok, Repo.all(CompetitionQuery.own_drafts(user.id))}
    end
  end

  @doc """
  An organizer's own competitions in ALL states.
  """
  @spec list_own_competitions(Accounts.actor()) ::
          {:ok, [Competition.t()]} | {:error, :invalid_actor | :not_found}
  def list_own_competitions(actor) do
    with {:ok, user} <- Accounts.get_actor(actor) do
      {:ok, Repo.all(CompetitionQuery.own_all(user.id))}
    end
  end

  @doc """
  Owner-console read: one owned competition's registrations.
  """
  @spec list_competition_registrations_with_details(Accounts.actor(), pos_integer()) ::
          {:ok, [map()]} | {:error, :not_found | :forbidden | :invalid_actor}
  def list_competition_registrations_with_details(actor, competition_id) do
    with {:ok, user} <- Accounts.get_actor(actor),
         {:ok, competition} <- fetch_owned_competition(user.id, competition_id) do
      {:ok, Repo.all(CompetitionQuery.registrations_with_details(competition.id))}
    end
  end

  @doc "Active recorder assignments of one round (owner view)."
  @spec list_round_recorders(pos_integer()) :: {:ok, [map()]}
  def list_round_recorders(round_id) do
    {:ok, Repo.all(RoundQuery.active_recorders(round_id))}
  end

  @doc """
  Rounds where the actor holds an ACTIVE recorder assignment.
  """
  @spec list_assigned_rounds(Accounts.actor()) ::
          {:ok, [map()]} | {:error, :invalid_actor | :not_found}
  def list_assigned_rounds(actor) do
    with {:ok, user} <- Accounts.get_actor(actor) do
      {:ok, Repo.all(RoundQuery.rounds_for_recorder(user.id))}
    end
  end

  defp fetch_owned_competition(organizer_id, competition_id) do
    case Repo.get(Competition, competition_id) do
      %Competition{organizer_id: ^organizer_id} = competition -> {:ok, competition}
      _ -> {:error, :not_found}
    end
  end

  @doc """
  Full catalog rows for the organizer creation form.
  """
  @spec list_catalog_disciplines() :: {:ok, [map()]}
  def list_catalog_disciplines do
    {:ok,
     Repo.all(
       from(d in CubeMeet.Competitions.Discipline,
         order_by: [asc: d.id],
         select: %{id: d.id, name: d.name, scoring_method: d.scoring_method}
       )
     )}
  end

  @doc """
  Rounds of one public competition.
  """
  @spec list_rounds(pos_integer()) :: {:ok, [map()]} | {:error, :not_found}
  def list_rounds(competition_id) do
    case Repo.get(Competition, competition_id) do
      %Competition{status: status} when status != :draft ->
        rounds =
          RoundQuery.list_with_discipline(competition_id)
          |> Repo.all()
          |> Enum.map(fn {round, discipline_name} ->
            %{
              id: round.id,
              competition_id: round.competition_id,
              competition_discipline_id: round.competition_discipline_id,
              discipline_name: discipline_name,
              number: round.number,
              name: round.name,
              status: round.status,
              format: round.format,
              attempt_count: round.attempt_count
            }
          end)

        {:ok, rounds}

      _ ->
        {:error, :not_found}
    end
  end

  @doc """
  Owner-only competition detail (drafts included) for the owner view.
  """
  @spec get_own_competition(Accounts.actor(), pos_integer()) ::
          {:ok, %{competition: Competition.t(), disciplines: [map()]}}
          | {:error, :invalid_actor | :not_found}
  def get_own_competition(actor, competition_id) do
    with {:ok, user} <- Accounts.get_actor(actor),
         %Competition{organizer_id: organizer_id} = competition <-
           Repo.get(Competition, competition_id),
         true <- organizer_id == user.id do
      disciplines =
        CompetitionQuery.offered(competition.id)
        |> Repo.all()
        |> Repo.preload(:discipline)

      {:ok, %{competition: competition, disciplines: disciplines}}
    else
      _ -> {:error, :not_found}
    end
  end

  @doc """
  Starts a scheduled round.
  """
  @spec start_round(Accounts.actor(), pos_integer()) ::
          {:ok, CubeMeet.Competitions.Round.t()}
          | {:error,
             :not_found
             | :forbidden
             | :invalid_actor
             | :round_not_scheduled
             | :competition_closed
             | :competition_not_open
             | :pending_registrations}
  defdelegate start_round(actor, round_id), to: RoundService, as: :start

  @doc "Closes an active round once every result is decided."
  @spec close_round(Accounts.actor(), pos_integer()) ::
          {:ok, CubeMeet.Competitions.Round.t()}
          | {:error,
             :not_found
             | :forbidden
             | :invalid_actor
             | :round_not_active
             | :round_incomplete
             | :competition_closed}
  defdelegate close_round(actor, round_id), to: RoundService, as: :close

  @doc "Reopens a closed round before final competition close."
  @spec reopen_round(Accounts.actor(), pos_integer()) ::
          {:ok, CubeMeet.Competitions.Round.t()}
          | {:error,
             :not_found | :forbidden | :invalid_actor | :round_not_closed | :competition_closed}
  defdelegate reopen_round(actor, round_id), to: RoundService, as: :reopen

  @doc "Assigns (or re-activates) a recorder for a round."
  @spec assign_recorder(Accounts.actor(), pos_integer(), Accounts.actor()) ::
          {:ok, CubeMeet.Competitions.RecorderAssignment.t()}
          | {:error, :not_found | :forbidden | :invalid_actor | :round_closed}
  defdelegate assign_recorder(actor, round_id, user_id), to: RoundService

  @doc "Revokes a recorder assignment (owner only, idempotent)."
  @spec revoke_recorder(Accounts.actor(), pos_integer(), Accounts.actor()) ::
          {:ok, CubeMeet.Competitions.RecorderAssignment.t()}
          | {:error, :not_found | :forbidden | :invalid_actor}
  defdelegate revoke_recorder(actor, round_id, user_id), to: RoundService

  @doc """
  Atomically increments `data_version` and returns the new value.
  """
  @spec bump_data_version(pos_integer()) :: pos_integer()
  defdelegate bump_data_version(competition_id), to: CompetitionService

  defp validate_public_status(nil), do: :ok

  defp validate_public_status(status) when status in @public_statuses, do: :ok
  defp validate_public_status(_status), do: {:error, :invalid_status}

  defp clamp_page_size(size) when is_integer(size) and size > 0, do: min(size, @max_page_size)
  defp clamp_page_size(_size), do: @default_page_size
end
