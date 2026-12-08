defmodule CubeMeet.Competitions.CompetitionService do
  @moduledoc """
  Transactional competition use-cases (UC01).
  """

  import Ecto.Changeset
  import Ecto.Query

  alias CubeMeet.Accounts
  alias CubeMeet.Accounts.User
  alias CubeMeet.Competitions.{Competition, CompetitionDiscipline, CompetitionQuery, Round}
  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Repo

  @doc "UC01: create a competition draft"
  @spec create(User.t() | pos_integer(), map()) ::
          {:ok, Competition.t()}
          | {:error, Ecto.Changeset.t()}
          | {:error, :forbidden | :invalid_actor | :not_found}
  def create(actor, attrs) do
    {discipline_ids, competition_attrs} = split_disciplines(attrs)

    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           :ok <- authorize_organizer(actor) do
        %Competition{organizer_id: actor.id}
        |> Competition.draft_changeset(competition_attrs)
        |> validate_catalog_ids(discipline_ids)
        |> Repo.insert()
        |> attach_disciplines(discipline_ids)
      end
    end)
  end

  @doc "UC01: edit a draft."
  @spec update_draft(User.t() | pos_integer(), pos_integer(), map()) ::
          {:ok, Competition.t()}
          | {:error, Ecto.Changeset.t() | :not_found | :forbidden | :not_draft | :invalid_actor}
  def update_draft(actor, competition_id, attrs) do
    {discipline_ids, competition_attrs} = split_disciplines(attrs)

    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           {:ok, competition} <- fetch_owned_draft(actor, competition_id),
           changeset <-
             competition
             |> Competition.draft_changeset(competition_attrs)
             |> validate_catalog_ids(discipline_ids),
           {:ok, updated} <- Repo.update(changeset),
           {:ok, updated} <- replace_disciplines(updated, discipline_ids) do
        # The whole edit plus exactly one version increment commit atomically.
        {:ok, %{updated | data_version: bump_data_version(updated.id)}}
      end
    end)
  end

  @doc """
  UC01: publish a draft
  """
  @spec publish(User.t() | pos_integer(), pos_integer()) ::
          {:ok, Competition.t()}
          | {:error, Ecto.Changeset.t() | :not_found | :forbidden | :not_draft | :invalid_actor}
  def publish(actor, competition_id) do
    Repo.service_transaction(fn ->
      with {:ok, actor} <- Accounts.get_actor(actor),
           :ok <- authorize_organizer(actor),
           {:ok, competition} <- fetch_owned_draft(actor, competition_id),
           offered <-
             CompetitionQuery.offered(competition.id)
             |> Repo.all()
             |> Repo.preload(:discipline),
           {:ok, published} <-
             competition
             |> Competition.publish_changeset(length(offered))
             |> change(status: :published, published_at: DateTime.utc_now(:second))
             |> Repo.update(),
           {:ok, _rounds} <- create_final_rounds(published, offered) do
        published = %{published | data_version: bump_data_version(published.id)}
        {:ok, published}
      end
    end)
    |> notify_competition(:competition_published)
  end

  @doc """
  Atomically increments `data_version`
  """
  @spec bump_data_version(pos_integer()) :: pos_integer()
  def bump_data_version(competition_id) do
    {1, _} =
      Repo.update_all(from(c in Competition, where: c.id == ^competition_id),
        inc: [data_version: 1]
      )

    Repo.one(from(c in Competition, where: c.id == ^competition_id, select: c.data_version))
  end

  defp authorize_organizer(%User{can_organize: true}), do: :ok
  defp authorize_organizer(%User{}), do: {:error, :forbidden}

  defp fetch_owned_draft(actor, competition_id) do
    with {:ok, competition} <- fetch_owned(actor, competition_id) do
      if Competition.draft?(competition), do: {:ok, competition}, else: {:error, :not_draft}
    end
  end

  defp fetch_owned(actor, competition_id) do
    case Repo.get(Competition, competition_id) do
      nil ->
        {:error, :not_found}

      competition ->
        if competition.organizer_id == actor.id,
          do: {:ok, competition},
          else: {:error, :forbidden}
    end
  end

  defp split_disciplines(attrs) do
    ids = Map.get(attrs, :discipline_ids) || Map.get(attrs, "discipline_ids")
    {ids, Map.drop(attrs, [:discipline_ids, "discipline_ids"])}
  end

  defp validate_catalog_ids(changeset, nil), do: changeset

  defp validate_catalog_ids(changeset, ids) do
    ids = Enum.uniq(ids)
    found = Repo.all(from(d in CubeMeet.Competitions.Discipline, where: d.id in ^ids))

    if length(found) == length(ids),
      do: changeset,
      else: add_error(changeset, :discipline_ids, "contains unknown disciplines")
  end

  defp attach_disciplines({:ok, competition}, ids), do: add_disciplines(competition, ids)
  defp attach_disciplines(error, _ids), do: error

  defp add_disciplines(competition, nil), do: {:ok, competition}

  defp add_disciplines(competition, ids) do
    ids
    |> Enum.uniq()
    |> Enum.reduce_while({:ok, competition}, fn discipline_id, _acc ->
      case Repo.insert(%CompetitionDiscipline{
             competition_id: competition.id,
             discipline_id: discipline_id
           }) do
        {:ok, _binding} -> {:cont, {:ok, competition}}
        error -> {:halt, error}
      end
    end)
  end

  defp replace_disciplines(competition, nil), do: {:ok, competition}

  defp replace_disciplines(competition, ids) do
    Repo.delete_all(
      from(cd in CompetitionDiscipline, where: cd.competition_id == ^competition.id)
    )

    add_disciplines(competition, ids)
  end

  defp create_final_rounds(competition, offered) do
    offered
    |> Enum.reduce_while({:ok, []}, fn binding, acc ->
      case insert_final_round(competition, binding) do
        {:ok, round} -> {:cont, {:ok, [round | elem(acc, 1)]}}
        error -> {:halt, error}
      end
    end)
  end

  # One generated final round per offered discipline (spec UC01 step 5).
  defp insert_final_round(competition, binding) do
    format = binding.discipline.scoring_method

    %Round{}
    |> change(
      competition_discipline_id: binding.id,
      competition_id: competition.id,
      number: 1,
      name: "Finále",
      status: :scheduled,
      format: format,
      attempt_count: Round.attempt_count_for(format),
      scheduled_start: competition.starts_at
    )
    |> Repo.insert()
  end

  defp notify_competition({:ok, competition}, event) do
    # After commit, invalidation first, then observer fan-out, then events.
    CubeMeet.Infrastructure.ResultsCache.invalidate_competition(competition.id)

    Events.broadcast_observer(event, %{
      competition_id: competition.id,
      data_version: competition.data_version
    })

    Events.broadcast(
      Events.competition_topic(competition.id),
      event,
      %{competition_id: competition.id, data_version: competition.data_version}
    )

    {:ok, competition}
  end

  defp notify_competition({:error, _} = error, _event), do: error
end
