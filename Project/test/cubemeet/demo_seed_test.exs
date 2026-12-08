defmodule CubeMeet.DemoSeedTest do
  @moduledoc """
  Seed safety (§20/R28): running the demo seed on a fresh throwaway
  database creates all demo identities/states through the public contexts;
  running it AGAIN is safe — users are not duplicated, the closed
  competition is skipped (find-or-skip) and only a new draft/open/running
  trio appears. No working database is touched.
  """

  use ExUnit.Case, async: false

  import Ecto.Query

  alias CubeMeet.{Accounts, Competitions, DemoSeed, Repo}
  alias CubeMeet.Competitions.Competition

  setup do
    path = Path.join(System.tmp_dir!(), "cubemeet-seed-#{System.unique_integer([:positive])}.db")
    repo_name = :"seed_repo_#{System.unique_integer([:positive])}"

    start_supervised!(
      {Repo,
       [
         database: path,
         pool_size: 3,
         pool: DBConnection.ConnectionPool,
         journal_mode: :wal,
         foreign_keys: :on,
         busy_timeout: 5000,
         default_transaction_mode: :immediate,
         name: repo_name
       ]}
    )

    on_exit(fn ->
      Repo.put_dynamic_repo(CubeMeet.Repo)
      Enum.each([path, path <> "-wal", path <> "-shm"], &File.rm/1)
    end)

    Repo.put_dynamic_repo(repo_name)

    Ecto.Migrator.run(Repo, [Path.join(:code.priv_dir(:cubemeet), "repo/migrations")], :up,
      all: true
    )

    :ok
  end

  test "seed creates all demo states; repeat is safe without duplicates" do
    first = DemoSeed.seed()

    assert length(first.users) == 7
    assert length(first.disciplines) == 6
    assert first.closed.status == :closed
    assert %{"open" => _} = %{"open" => first.fresh.open.id}

    # 6×6×6 Mo3 discipline is seeded exactly once with the Mo3 scoring method
    # (rounds are generated on publish; generation is covered by context tests).
    assert count_discipline() == 1

    assert Repo.one!(
             from(d in CubeMeet.Competitions.Discipline,
               where: d.name == "6×6×6 Cube",
               select: d.scoring_method
             )
           ) == :mean_of_three

    # Closed competition really went through publication with final results.
    closed = Repo.one!(from(c in Competition, where: c.name == ^"Demo uzavřená soutěž (seed)"))
    assert closed.status == :closed
    assert closed.results_published_at != nil

    organizer =
      Repo.one!(from(u in Accounts.User, where: u.email == ^"organizator@demo.cubemeet.cz"))

    assert organizer.can_organize

    # Running state: one approved contestant, 3 of 5 attempts recorded.
    running = Repo.get!(Competition, first.fresh.running.id)
    assert running.status == :running

    # Second run: users stable, closed skipped, fresh trio appended; the Mo3
    # catalog discipline stays a single row.
    second = DemoSeed.seed()
    assert length(second.users) == length(first.users)
    assert Repo.aggregate(from(u in Accounts.User), :count) == 7
    assert second.closed.status == :already_seeded
    assert Repo.aggregate(from(c in Competition, where: c.status == :closed), :count) == 1
    assert Repo.aggregate(from(c in Competition, where: c.status == :draft), :count) == 2
    assert Repo.aggregate(from(c in Competition, where: c.status == :published), :count) == 2
    assert Repo.aggregate(from(c in Competition, where: c.status == :running), :count) == 2
    assert second.fresh.open.id != first.fresh.open.id
    assert count_discipline() == 1
  end

  defp count_discipline do
    Repo.aggregate(
      from(d in CubeMeet.Competitions.Discipline, where: d.name == "6×6×6 Cube"),
      :count
    )
  end

  test "guard allows non-production runs and ALWAYS refuses production" do
    assert DemoSeed.guard!() == :ok
    assert DemoSeed.guard!(:test) == :ok
    assert DemoSeed.guard!(:dev) == :ok

    # No bypass: production is refused even with the legacy CUBEMET_SEED=1.
    previous = System.get_env("CUBEMET_SEED")
    System.put_env("CUBEMET_SEED", "1")

    assert_raise(RuntimeError, ~r/refuses production/i, fn -> DemoSeed.guard!(:prod) end)

    # Restore the PREVIOUS environment value, not an unconditional delete.
    case previous do
      nil -> System.delete_env("CUBEMET_SEED")
      value -> System.put_env("CUBEMET_SEED", value)
    end

    assert System.get_env("CUBEMET_SEED") == previous
  end
end
