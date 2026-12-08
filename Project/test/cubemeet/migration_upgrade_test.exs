defmodule CubeMeet.MigrationUpgradeTest do
  @moduledoc """
  Durable isolated upgrade regressions for migration `20261130160000`
  (verifier findings F13/F14): every test builds a temporary SQLite database,
  drives the real migration chain with `Ecto.Migrator`, and asserts on
  versions and persisted rows — without touching the working databases.
  """

  use ExUnit.Case, async: false

  alias CubeMeet.MigrationRepo

  @migrations Path.join(:code.priv_dir(:cubemeet), "repo/migrations")
  @pre_mo3_head 20_261_130_160_000
  @head 20_261_208_000_000
  @all_heads [20_261_130_120_000, 20_261_130_140_000, @pre_mo3_head, @head]
  @now "2026-11-30T00:00:00Z"

  setup do
    path = Path.join(System.tmp_dir!(), "cubemeet-mig-#{System.unique_integer([:positive])}.db")

    Application.put_env(:cubemeet, MigrationRepo,
      database: path,
      pool_size: 1,
      foreign_keys: :on,
      busy_timeout: 5000
    )

    start_supervised!(MigrationRepo)

    on_exit(fn ->
      Enum.each([path, path <> "-wal", path <> "-shm"], &File.rm/1)
    end)

    %{repo: MigrationRepo}
  end

  # -- helpers --------------------------------------------------------------

  defp migrate(opts \\ []), do: Ecto.Migrator.run(MigrationRepo, [@migrations], :up, opts)

  defp q(sql), do: MigrationRepo.query!(sql, []).rows

  defp versions, do: q("SELECT version FROM schema_migrations") |> List.flatten()

  defp assert_blocked(expected, fun) do
    try do
      fun.()
      raise ExUnit.AssertionError, message: "expected migration block: #{expected}"
    rescue
      e in [RuntimeError, Exqlite.Error] ->
        assert Exception.message(e) =~ expected, "unexpected error: #{Exception.message(e)}"
    end
  end

  # Reruns the (still blocked) migration and returns the raised message.
  defp blocked_message do
    try do
      migrate(all: true)
      raise ExUnit.AssertionError, message: "expected a migration block"
    rescue
      e in [RuntimeError, Exqlite.Error] -> Exception.message(e)
    end
  end

  # Minimal consistent chain valid at every historical stage; `dnf_time` is a
  # raw SQL fragment ("NULL" or a literal) and credentials start empty.
  defp chain(base, dnf_time \\ "NULL") do
    q(
      "INSERT INTO users (id, name, email, hashed_password, can_organize, inserted_at, updated_at) " <>
        "VALUES (#{base}, 'Org', 'org#{base}@test.cz', '', 1, '#{@now}', '#{@now}')"
    )

    q(
      "INSERT INTO competitions (id, organizer_id, name, location, capacity, status, data_version, inserted_at, updated_at) " <>
        "VALUES (#{base}, #{base}, 'C#{base}', 'L', 4, 'running', 1, '#{@now}', '#{@now}')"
    )

    q(
      "INSERT INTO disciplines (id, name, puzzle_type, scoring_method, inserted_at, updated_at) " <>
        "VALUES (#{base}, 'D#{base}', '3x3x3', 'average_of_five', '#{@now}', '#{@now}')"
    )

    q(
      "INSERT INTO competition_disciplines (id, competition_id, discipline_id, inserted_at, updated_at) " <>
        "VALUES (#{base}, #{base}, #{base}, '#{@now}', '#{@now}')"
    )

    q(
      "INSERT INTO rounds (id, competition_discipline_id, competition_id, number, name, status, format, attempt_count, inserted_at, updated_at) " <>
        "VALUES (#{base}, #{base}, #{base}, 1, 'F', 'active', 'average_of_five', 5, '#{@now}', '#{@now}')"
    )

    q(
      "INSERT INTO registrations (id, competition_id, user_id, submitted_at, status, inserted_at, updated_at) " <>
        "VALUES (#{base}, #{base}, #{base}, '#{@now}', 'approved', '#{@now}', '#{@now}')"
    )

    q(
      "INSERT INTO discipline_participations (id, registration_id, competition_discipline_id, competition_id, inserted_at, updated_at) " <>
        "VALUES (#{base}, #{base}, #{base}, #{base}, '#{@now}', '#{@now}')"
    )

    q(
      "INSERT INTO round_results (id, discipline_participation_id, round_id, competition_discipline_id, result_status, inserted_at, updated_at) " <>
        "VALUES (#{base}, #{base}, #{base}, #{base}, 'in_progress', '#{@now}', '#{@now}')"
    )

    Enum.each(1..3, fn n ->
      q(
        "INSERT INTO attempts (id, round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
          "VALUES (#{base}0#{n}, #{base}, #{n}, #{900 + n}, 0, 'ok', '#{@now}', '#{@now}')"
      )
    end)

    q(
      "INSERT INTO attempts (id, round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
        "VALUES (#{base}004, #{base}, 4, #{dnf_time}, 0, 'dnf', '#{@now}', '#{@now}')"
    )
  end

  defp extra_user(id, email, hash \\ "") do
    q(
      "INSERT INTO users (id, name, email, hashed_password, can_organize, inserted_at, updated_at) " <>
        "VALUES (#{id}, 'U#{id}', '#{email}', '#{hash}', 0, '#{@now}', '#{@now}')"
    )
  end

  # -- valid paths ----------------------------------------------------------

  test "fresh database reaches head with auth structures gone and seed stays idempotent" do
    migrate(all: true)
    assert versions() == @all_heads

    seed = fn attrs ->
      MigrationRepo.insert(
        CubeMeet.Competitions.Discipline.changeset(
          struct(CubeMeet.Competitions.Discipline),
          attrs
        ),
        on_conflict: :nothing,
        conflict_target: :name
      )
    end

    for attrs <- [
          %{name: "3×3×3 Cube", puzzle_type: "3x3x3", scoring_method: :average_of_five},
          %{name: "2×2×2 Cube", puzzle_type: "2x2x2", scoring_method: :average_of_five}
        ] do
      seed.(attrs)
      seed.(attrs)
    end

    assert q("SELECT COUNT(*) FROM disciplines") == [[2]]
    assert Enum.count(q("SELECT name FROM sqlite_master WHERE type='table'")) == 12
    assert q("SELECT COUNT(*) FROM sqlite_master WHERE name IN ('user_tokens')") == [[0]]
    # PRAGMA table_info rows are [cid, name, type, notnull, dflt_value, pk];
    # the auth column must be gone by name.
    column_names = q("PRAGMA table_info(users)") |> Enum.map(&Enum.at(&1, 1))
    refute "hashed_password" in column_names
  end

  test "valid populated initial (120000) upgrade keeps data; DNF with NULL time stays usable" do
    migrate(to: 20_261_130_120_000)
    chain(100_000, "NULL")
    extra_user(100_100, "Legacy@Test.CZ ")

    migrate(all: true)
    assert versions() == @all_heads

    # Business rows and DNF-NULL row survive; the row remains updatable.
    assert q("SELECT status, typeof(time_cs), time_cs FROM attempts WHERE id = 100000004") == [
             ["dnf", "null", nil]
           ]

    q("UPDATE attempts SET updated_at = '#{@now}' WHERE id = 100000004")
    assert q("SELECT COUNT(*) FROM users") == [[2]]
  end

  test "valid populated T2C (140000) upgrade; corrected shape accepts NULL-time DNF" do
    migrate(to: 20_261_130_140_000)
    chain(200_000, "1234")

    migrate(all: true)
    assert versions() == @all_heads

    assert q("SELECT status, typeof(time_cs) FROM attempts WHERE id = 200000004") == [
             ["dnf", "integer"]
           ]

    # On the upgraded head a NULL-time DNF is now accepted (F9).
    q(
      "INSERT INTO attempts (id, round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
        "VALUES (2000005, 200000, 5, NULL, 0, 'dnf', '#{@now}', '#{@now}')"
    )

    assert q("SELECT typeof(time_cs) FROM attempts WHERE id = 2000005") == [["null"]]
  end

  # -- blocked preflight classes: version and rows intact at the step --------

  describe "blocked preflight classes" do
    test "fractional ok time", %{repo: repo} do
      migrate(to: 20_261_130_120_000)
      chain(300_000)

      q(
        "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
          "VALUES (300000, 7, 684.5, 0, 'ok', '#{@now}', '#{@now}')"
      )

      assert_blocked("attempts.time_cs shape", fn -> migrate(all: true) end)
      assert versions() == [20_261_130_120_000, 20_261_130_140_000]

      assert repo.query!("SELECT COUNT(*) FROM attempts WHERE attempt_number = 7", []).rows == [
               [1]
             ]
    end

    test "non-integer attempt number (the CHECK-reachable shape class)" do
      migrate(to: 20_261_130_120_000)
      chain(310_000)

      # A negative number cannot pass the base CHECK; the reachable legacy
      # shape violation is a non-integer stored value (2.5 compares > 0).
      q(
        "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
          "VALUES (310000, 2.5, 1000, 0, 'ok', '#{@now}', '#{@now}')"
      )

      assert_blocked("attempts.attempt_number shape", fn -> migrate(all: true) end)
      assert versions() == [20_261_130_120_000, 20_261_130_140_000]
      assert q("SELECT COUNT(*) FROM attempts WHERE attempt_number = 2.5") == [[1]]
    end

    test "attempt number beyond parent attempt_count" do
      migrate(to: 20_261_130_120_000)
      chain(320_000)

      q(
        "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
          "VALUES (320000, 6, 1000, 0, 'ok', '#{@now}', '#{@now}')"
      )

      assert_blocked("beyond parent rounds.attempt_count", fn -> migrate(all: true) end)
      assert versions() == [20_261_130_120_000, 20_261_130_140_000]
      assert q("SELECT COUNT(*) FROM attempts WHERE attempt_number = 6") == [[1]]
    end

    test "blank rejected-registration reason" do
      migrate(to: 20_261_130_120_000)
      chain(330_000)
      extra_user(330_100, "reject-me@test.cz")

      q(
        "INSERT INTO registrations (competition_id, user_id, submitted_at, status, rejection_reason, inserted_at, updated_at) " <>
          "VALUES (330000, 330100, '#{@now}', 'rejected', '   ', '#{@now}', '#{@now}')"
      )

      assert_blocked("registrations blank rejection_reason", fn -> migrate(all: true) end)
      assert versions() == [20_261_130_120_000, 20_261_130_140_000]
      assert q("SELECT COUNT(*) FROM registrations WHERE rejection_reason = '   '") == [[1]]
    end

    test "blank corrected audit reason" do
      migrate(to: 20_261_130_120_000)
      chain(340_000)

      q(
        "INSERT INTO attempt_changes (attempt_id, user_id, changed_at, change_type, reason, new_values) " <>
          "VALUES (34000001, 340000, '#{@now}', 'corrected', '   ', '{}')"
      )

      assert_blocked("attempt_changes blank corrected reason", fn -> migrate(all: true) end)
      assert versions() == [20_261_130_120_000, 20_261_130_140_000]

      assert q("SELECT COUNT(*) FROM attempt_changes WHERE reason = '   '") == [[1]]
    end

    test "unsupported non-ASCII email" do
      migrate(to: 20_261_130_120_000)
      chain(350_000)
      # id 88 is printable ASCII 'X': without charlists: :as_lists the report
      # would render it as the ambiguous ~c"X" instead of the numeric id.
      extra_user(88, "É-test@test.cz")

      assert_blocked("users non-printable-ASCII email", fn -> migrate(all: true) end)

      error_message = blocked_message()
      assert error_message =~ "affected ids [88]"
      refute error_message =~ "~c"
      assert q("SELECT COUNT(*) FROM users WHERE email = 'É-test@test.cz'") == [[1]]
      assert versions() == [20_261_130_120_000, 20_261_130_140_000]
    end

    test "nonempty token row" do
      migrate(to: 20_261_130_120_000)
      chain(360_000)
      extra_user(360_100, "token-holder@test.cz")

      q(
        "INSERT INTO user_tokens (user_id, token, context, expires_at, inserted_at, updated_at) " <>
          "VALUES (360100, 'legacy-token-hash', 'bearer', '#{@now}', '#{@now}', '#{@now}')"
      )

      assert_blocked("user_tokens still holds 1 persisted token row", fn -> migrate(all: true) end)

      assert versions() == [20_261_130_120_000, 20_261_130_140_000]
      assert q("SELECT COUNT(*) FROM user_tokens") == [[1]]
    end

    test "F13: nonempty legacy password hash blocks with numeric ids, never hash values" do
      migrate(to: 20_261_130_120_000)
      chain(370_000)
      # id 88 renders as the charlist ~c"X" under default inspect; the block
      # message must still report the unambiguous numeric id.
      extra_user(88, "hash-holder@test.cz", "$2b$12$legacyhashmaterialnotarealhash")

      assert_blocked("nonempty legacy password hash", fn -> migrate(all: true) end)
      assert versions() == [20_261_130_120_000, 20_261_130_140_000]

      # Credential preserved untouched; the report names ids, never values.
      assert q("SELECT hashed_password FROM users WHERE id = 88") == [
               ["$2b$12$legacyhashmaterialnotarealhash"]
             ]

      error_message = blocked_message()
      assert error_message =~ "user ids [88]"
      refute error_message =~ "~c"
      refute error_message =~ "legacyhashmaterial"

      # Explicit retirement unblocks the same database (safe documented path).
      q("UPDATE users SET hashed_password = '' WHERE id = 88")
      migrate(all: true)
      assert versions() == @all_heads
      assert q("SELECT COUNT(*) FROM users") == [[2]]
    end
  end

  # -- 6×6×6 / mean_of_three upgrade (scoped amendment) -------------------------

  describe "mean_of_three upgrade" do
    test "a rebuild failure rolls back prior DDL and preserves the old graph" do
      migrate(to: 20_261_130_140_000)
      chain(390_000, "1234")
      migrate(to: @pre_mo3_head)
      q("CREATE TABLE rounds_new (id INTEGER)")

      assert_blocked("already exists", fn -> migrate(all: true) end)
      assert versions() == [20_261_130_120_000, 20_261_130_140_000, @pre_mo3_head]

      assert q("SELECT id, scoring_method FROM disciplines WHERE id = 390000") ==
               [[390_000, "average_of_five"]]

      assert q("SELECT COUNT(*) FROM attempts WHERE round_result_id = 390000") == [[4]]
      assert q("PRAGMA foreign_key_check") == []
      assert q("PRAGMA foreign_keys") == [[1]]
      q("DROP TABLE rounds_new")
      migrate(all: true)
      assert versions() == @all_heads
    end

    test "populated old-head upgrade preserves rows, audit, FK graph and all guards" do
      # Build the populated chain at 140000 (chain fixtures predate the auth
      # removal and its strict DNF shape), then upgrade across BOTH later
      # migrations.
      migrate(to: 20_261_130_140_000)
      chain(400_000, "1234")

      # Append-only audit created before the upgrade must survive the rebuild.
      q(
        "INSERT INTO attempt_changes (attempt_id, user_id, changed_at, change_type, reason, new_values) " <>
          "VALUES (40000001, 400000, '#{@now}', 'created', NULL, '{}')"
      )

      migrate(all: true)
      assert versions() == @all_heads

      # Rows identical, FK graph clean, audit intact and still append-only.
      assert q("SELECT id, format, attempt_count FROM rounds WHERE id = 400000") == [
               [400_000, "average_of_five", 5]
             ]

      assert q("SELECT COUNT(*) FROM attempts WHERE round_result_id = 400000") == [[4]]
      assert q("SELECT change_type, reason FROM attempt_changes") == [["created", nil]]
      assert q("PRAGMA foreign_key_check") == []

      assert_raise Exqlite.Error, ~r/append-only/, fn ->
        q("UPDATE attempt_changes SET reason = 'x'")
      end

      # Old format/count checks retained (unchanged shapes still guarded).
      assert_raise Exqlite.Error, ~r/CHECK constraint failed/, fn ->
        insert_round(410_000, "best_of_three", 5)
      end

      # Mo3 is now valid with exactly 3 attempts…
      insert_round(410_000, "mean_of_three", 3)
      insert_result(410_001, 410_000)

      # …while a fourth attempt stays blocked by the trigger chain (its body
      # joins the rebuilt rounds table by name) and the format/count pair.
      assert_raise Exqlite.Error, ~r/exceeds the round attempt_count/, fn ->
        q(
          "INSERT INTO attempts (id, round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
            "VALUES (4100011, 410001, 4, 1000, 0, 'ok', '#{@now}', '#{@now}')"
        )
      end

      assert_raise Exqlite.Error, ~r/CHECK constraint failed/, fn ->
        insert_round(420_000, "mean_of_three", 5)
      end

      # The shrink guard trigger was recreated on the rebuilt table.
      assert ["rounds_attempt_count_shrink_guard"] =
               q("SELECT name FROM sqlite_master WHERE type = 'trigger' AND tbl_name = 'rounds'")
               |> List.flatten()

      q(
        "INSERT INTO attempts (id, round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
          "VALUES (4100012, 410001, 1, 1000, 0, 'ok', '#{@now}', '#{@now}')"
      )

      # The Ao5 round (400000) holds attempt_number 4; shrinking below it is
      # blocked by the recreated BEFORE trigger (it fires before the CHECK).
      assert_raise Exqlite.Error, ~r/cannot shrink/, fn ->
        q("UPDATE rounds SET attempt_count = 3 WHERE id = 400000")
      end
    end

    test "downgrade refuses while Mo3 rows exist, then restores legacy checks" do
      migrate(all: true)
      insert_discipline(500_000, "mean_of_three")

      assert_blocked("cannot downgrade: 1 mean_of_three rows exist", fn ->
        Ecto.Migrator.run(MigrationRepo, [@migrations], :down, to: @head)
      end)

      assert versions() == @all_heads
      assert q("SELECT scoring_method FROM disciplines WHERE id = 500000") == [["mean_of_three"]]

      q("DELETE FROM disciplines WHERE id = 500000")

      # `:down, to:` is inclusive, so targeting the Mo3 version itself undoes
      # exactly this migration; the legacy checks are back and mean_of_three
      # is rejected again.
      Ecto.Migrator.run(MigrationRepo, [@migrations], :down, to: @head)
      assert versions() == [20_261_130_120_000, 20_261_130_140_000, @pre_mo3_head]

      assert_raise Exqlite.Error, ~r/CHECK constraint failed/, fn ->
        insert_discipline(500_100, "mean_of_three")
      end
    end
  end

  defp insert_round(id, format, attempt_count) do
    q(
      "INSERT INTO rounds (id, competition_discipline_id, competition_id, number, name, status, format, attempt_count, inserted_at, updated_at) " <>
        "VALUES (#{id}, 400000, 400000, 2, 'F2', 'scheduled', '#{format}', #{attempt_count}, '#{@now}', '#{@now}')"
    )
  end

  defp insert_result(id, round_id) do
    q(
      "INSERT INTO round_results (id, discipline_participation_id, round_id, competition_discipline_id, result_status, inserted_at, updated_at) " <>
        "VALUES (#{id}, 400000, #{round_id}, 400000, 'in_progress', '#{@now}', '#{@now}')"
    )
  end

  defp insert_discipline(id, scoring_method) do
    q(
      "INSERT INTO disciplines (id, name, puzzle_type, scoring_method, inserted_at, updated_at) " <>
        "VALUES (#{id}, 'D#{id}', '6x6x6', '#{scoring_method}', '#{@now}', '#{@now}')"
    )
  end
end
