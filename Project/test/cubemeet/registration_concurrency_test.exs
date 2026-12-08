defmodule CubeMeet.RegistrationConcurrencyTest do
  @moduledoc """
  Durable concurrency and atomicity evidence (R22/R26, R19 rollback/event):

  * last-place race — two workers each hold an independently checked-out
    normal-pool connection BEFORE a ready/release barrier, with per-connection
    (temp table) evidence of distinctness; exactly one approval may win;
  * a forced partial-write failure (isolated test-scoped constraint) proves
    the whole submit rolls back with no version bump and no event;
  * positive events are observed together with the committed state read from
    an independent connection.

  Everything runs on a temporary WAL SQLite database through a dynamic
  `CubeMeet.Repo` instance (default connection pool, pool_size 2) — NOT the
  shared SQL Sandbox. No sleeps, no production test hooks.
  """

  use ExUnit.Case, async: false

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Registrations}
  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}
  alias CubeMeet.Repo

  @migrations Path.join(:code.priv_dir(:cubemeet), "repo/migrations")
  @await 30_000

  setup do
    path = Path.join(System.tmp_dir!(), "cubemeet-race-#{System.unique_integer([:positive])}.db")
    repo_name = :"race_repo_#{System.unique_integer([:positive])}"

    start_supervised!(
      {Repo,
       [
         database: path,
         pool_size: 2,
         pool: DBConnection.ConnectionPool,
         journal_mode: :wal,
         foreign_keys: :on,
         busy_timeout: 5000,
         default_transaction_mode: :immediate,
         name: repo_name
       ]}
    )

    on_exit(fn ->
      Enum.each([path, path <> "-wal", path <> "-shm"], &File.rm/1)
    end)

    Repo.put_dynamic_repo(repo_name)
    Ecto.Migrator.run(Repo, [@migrations], :up, all: true)

    %{repo_name: repo_name, organizer: Fixtures.organizer()}
  end

  defp seed_published(organizer, overrides \\ [], discipline_count \\ 1) do
    disciplines = Enum.map(1..discipline_count, fn _ -> Fixtures.discipline() end)

    attrs =
      Fixtures.valid_competition_attrs()
      |> Map.merge(Map.new(overrides))
      |> Map.put(:discipline_ids, Enum.map(disciplines, & &1.id))

    {:ok, competition} = Competitions.create_competition(organizer, attrs)
    {:ok, competition} = Competitions.publish_competition(organizer, competition.id)

    offered_ids =
      CubeMeet.Competitions.CompetitionQuery.offered(competition.id)
      |> Repo.all()
      |> Enum.map(& &1.id)

    %{competition: competition, offered_ids: offered_ids}
  end

  # -- R26: two held checkouts, ready barrier, then release -------------------

  test "two simultaneous held checkouts race the last free place; exactly one wins", %{
    repo_name: repo_name,
    organizer: organizer
  } do
    %{competition: competition, offered_ids: ids} = seed_published(organizer, capacity: 1)

    competitors = Enum.map(1..2, fn _ -> Fixtures.user() end)

    [first, second] =
      Enum.map(competitors, fn competitor ->
        {:ok, registration} = Registrations.submit_registration(competitor, competition.id, ids)
        registration
      end)

    parent = self()

    workers =
      [{:a, first}, {:b, second}]
      |> Enum.map(fn {tag, registration} ->
        Task.async(fn ->
          Repo.put_dynamic_repo(repo_name)

          Repo.checkout(fn ->
            # Temp tables live per SQLite connection: a worker seeing exactly
            # its own marker proves it holds a distinct checked-out connection.
            Repo.query!("CREATE TEMP TABLE IF NOT EXISTS marker_#{tag} (x)")

            markers =
              Repo.query!("SELECT name FROM temp.sqlite_master WHERE name LIKE 'marker_%'").rows

            send(parent, {:ready, tag, markers})

            receive do
              :release -> :ok
            after
              @await -> raise "worker #{tag} never released"
            end

            Registrations.approve_registration(organizer, registration.id)
          end)
        end)
      end)

    # Both workers hold their own checkout BEFORE either is released; a
    # shared connection would surface both markers in one worker's view.
    ready =
      for _ <- 1..2 do
        receive do
          {:ready, tag, markers} -> {tag, markers}
        after
          @await -> flunk("workers never became ready")
        end
      end

    assert Enum.sort(ready) == [{:a, [["marker_a"]]}, {:b, [["marker_b"]]}]

    for task <- workers, do: send(task.pid, :release)
    results = Enum.map(workers, &Task.await(&1, @await))

    approved = Enum.count(results, &match?({:ok, %Registration{status: :approved}}, &1))

    rejected =
      Enum.count(
        results,
        &match?(
          {:ok, %Registration{status: :rejected, rejection_reason: r}}
          when is_binary(r) and r != "",
          &1
        )
      )

    busy = Enum.count(results, &match?({:error, :database_busy}, &1))

    # Exactly one approval wins; the loser is either rejected with a
    # persisted reason or an explicit retryable conflict — never approved.
    assert approved == 1
    assert approved + rejected + busy == 2

    rows = Repo.all(Registration)
    assert length(rows) == 2
    assert Enum.count(rows, &(&1.status == :approved)) == 1
    assert Enum.count(rows, &(&1.status in [:rejected, :pending])) == 1

    competition = Repo.get!(Competition, first.competition_id)
    assert competition.capacity == 1
    assert competition.data_version >= 2
  end

  # -- R19/R24: forced partial-write rollback with no event -------------------

  test "forced participation failure rolls back atomically, version intact, no event", %{
    organizer: organizer
  } do
    %{competition: competition, offered_ids: ids} = seed_published(organizer, [], 2)
    competitor = Fixtures.user()

    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{competition.id}")
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "user:#{competitor.id}")

    # Isolated, test-scoped constraint on the throwaway DB (standard Ecto
    # API, no production hook): only ONE participation per registration, so
    # the second participation insert fails after two successful writes.
    Repo.query!(
      "CREATE UNIQUE INDEX test_one_participation ON discipline_participations (registration_id)"
    )

    assert_raise Ecto.ConstraintError, fn ->
      Registrations.submit_registration(competitor, competition.id, ids)
    end

    # No partial write survived: no registration, no participations, and the
    # competition version is exactly the post-publish value.
    assert Repo.all(Registration) == []
    assert Repo.all(DisciplineParticipation) == []
    assert Repo.reload!(competition).data_version == 2

    refute_received {:registration_submitted, _}
  end

  # -- R19: positive events observe committed state ----------------------------

  test "submit broadcasts after commit; independent connection sees the same version", %{
    repo_name: repo_name,
    organizer: organizer
  } do
    %{competition: competition, offered_ids: ids} = seed_published(organizer)
    competitor = Fixtures.user()

    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{competition.id}")
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "user:#{competitor.id}")

    assert {:ok, _registration} =
             Registrations.submit_registration(competitor, competition.id, ids)

    assert_received {:registration_submitted,
                     %{data_version: version, competition_id: cid, status: :pending}}

    assert cid == competition.id

    # A separate process/connection reads the committed database state.
    committed =
      Task.async(fn ->
        Repo.put_dynamic_repo(repo_name)

        Repo.one(from(c in Competition, where: c.id == ^competition.id, select: c.data_version))
      end)
      |> Task.await(@await)

    assert committed == version
    assert Repo.reload!(competition).data_version == committed
  end
end
