defmodule CubeMeet.Repo.Migrations.MeanOfThreeFormats do
  @moduledoc """
  6×6×6 / Mean of Three (scoped amendment): extend the `disciplines.scoring_method`
  and `rounds.format` CHECK constraints with `mean_of_three` (3 attempts).

  SQLite cannot ALTER a CHECK constraint, so both tables are rebuilt with the
  official copy procedure (create new, copy rows, drop old, rename, recreate
  indexes/triggers). It is additive: every other column, FK graph, index,
  trigger and stored row is preserved; `PRAGMA foreign_key_check` must be empty
  before the upgrade finishes. `foreign_keys` cannot change inside a
  transaction, so the rebuild uses an explicit transaction after disabling
  foreign keys on the checked-out connection.
  """

  use Ecto.Migration

  @disable_ddl_transaction true

  @discipline_columns "id, name, puzzle_type, scoring_method, inserted_at, updated_at"

  @round_columns """
  id, competition_discipline_id, competition_id, number, name, status, format,
  attempt_count, scheduled_start, inserted_at, updated_at
  """

  @shrink_guard """
  CREATE TRIGGER rounds_attempt_count_shrink_guard BEFORE UPDATE OF attempt_count ON rounds
  WHEN EXISTS (
    SELECT 1 FROM round_results rr JOIN attempts a ON a.round_result_id = rr.id
    WHERE rr.round_id = NEW.id AND a.attempt_number > NEW.attempt_count
  )
  BEGIN SELECT RAISE(ABORT, 'rounds.attempt_count cannot shrink below an existing attempts.attempt_number'); END
  """

  # Triggers on OTHER tables whose bodies join `rounds`: they must be dropped
  # before the rounds drop/rename (the rename re-parses the schema and fails
  # on the dangling name) and recreated verbatim afterwards.
  @rounds_referencing_triggers [
    {"attempts_number_within_round_insert",
     """
     CREATE TRIGGER attempts_number_within_round_insert BEFORE INSERT ON attempts
     WHEN EXISTS (
       SELECT 1 FROM round_results rr JOIN rounds r ON r.id = rr.round_id
       WHERE rr.id = NEW.round_result_id AND NEW.attempt_number > r.attempt_count
     )
     BEGIN SELECT RAISE(ABORT, 'attempts.attempt_number exceeds the round attempt_count'); END
     """},
    {"attempts_number_within_round_update",
     """
     CREATE TRIGGER attempts_number_within_round_update BEFORE UPDATE OF round_result_id, attempt_number ON attempts
     WHEN EXISTS (
       SELECT 1 FROM round_results rr JOIN rounds r ON r.id = rr.round_id
       WHERE rr.id = NEW.round_result_id AND NEW.attempt_number > r.attempt_count
     )
     BEGIN SELECT RAISE(ABORT, 'attempts.attempt_number exceeds the round attempt_count'); END
     """},
    {"round_results_round_move_guard",
     """
     CREATE TRIGGER round_results_round_move_guard BEFORE UPDATE OF round_id ON round_results
     WHEN EXISTS (
       SELECT 1 FROM attempts a JOIN rounds r ON r.id = NEW.round_id
       WHERE a.round_result_id = NEW.id AND a.attempt_number > r.attempt_count
     )
     BEGIN SELECT RAISE(ABORT, 'round_results.round_id cannot move to a round whose attempt_count is below a stored attempts.attempt_number'); END
     """}
  ]

  def up do
    # The rebuild must run on ONE pooled connection: `PRAGMA foreign_keys` is
    # per-connection and another connection's stale schema cache breaks the
    # rename. The checkout is reentrant, so every `ddl!` below shares it.
    repo().checkout(&upgrade!/0, timeout: :infinity)
  end

  defp upgrade! do
    rebuild!(:mo3)
  end

  # Guarded rollback: stored Mo3 data has no older-format home, so the downgrade
  # refuses while any mean_of_three row exists (nothing is silently erased).
  def down do
    repo().checkout(&downgrade!/0, timeout: :infinity)
  end

  defp downgrade! do
    mo3 =
      repo().query!(
        "SELECT (SELECT COUNT(*) FROM rounds WHERE format = 'mean_of_three') + " <>
          "(SELECT COUNT(*) FROM disciplines WHERE scoring_method = 'mean_of_three')",
        []
      ).rows
      |> hd()
      |> hd()

    if mo3 > 0 do
      raise "cannot downgrade: #{mo3} mean_of_three rows exist (delete or convert them first)"
    end

    rebuild!(:legacy)
  end

  defp rebuild!(shape) do
    ddl!("PRAGMA foreign_keys = OFF")

    # shortcut: a crash after COMMIT but before Ecto records the version needs
    # operator reconciliation; integrate version recording to eliminate the gap.
    try do
      ddl!("BEGIN IMMEDIATE")

      try do
        rebuild_disciplines(shape)
        rebuild_rounds(shape)
        recreate_round_objects()
        assert_referential_integrity!()
        ddl!("COMMIT")
      rescue
        error ->
          ddl!("ROLLBACK")
          reraise error, __STACKTRACE__
      end
    after
      ddl!("PRAGMA foreign_keys = ON")
    end
  end

  # Official SQLite table-rebuild order (sqlite.org/lang_altertable): drop the
  # old table BEFORE renaming, so trigger bodies and FK clauses that name
  # `disciplines`/`rounds` keep pointing at the final name without rewrites.
  defp rebuild_disciplines(shape) do
    ddl!("""
    CREATE TABLE disciplines_new (
      id INTEGER PRIMARY KEY,
      name TEXT NOT NULL,
      puzzle_type TEXT NOT NULL,
      scoring_method TEXT NOT NULL CHECK (scoring_method IN #{scoring_values(shape)}),
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    """)

    ddl!(
      "INSERT INTO disciplines_new (#{@discipline_columns}) SELECT #{@discipline_columns} FROM disciplines"
    )

    ddl!("DROP TABLE disciplines")
    ddl!("ALTER TABLE disciplines_new RENAME TO disciplines")
    ddl!("CREATE UNIQUE INDEX disciplines_name_index ON disciplines (name)")
  end

  defp rebuild_rounds(:mo3) do
    ddl!("""
    CREATE TABLE rounds_new (
      id INTEGER PRIMARY KEY,
      competition_discipline_id INTEGER NOT NULL,
      competition_id INTEGER NOT NULL,
      number INTEGER NOT NULL CHECK (number > 0),
      name TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'active', 'closed')),
      format TEXT NOT NULL CHECK (format IN ('average_of_five', 'best_of_three', 'mean_of_three')),
      attempt_count INTEGER NOT NULL,
      scheduled_start TEXT,
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK (
        (format = 'average_of_five' AND attempt_count = 5) OR
        (format = 'best_of_three' AND attempt_count = 3) OR
        (format = 'mean_of_three' AND attempt_count = 3)
      ),
      FOREIGN KEY (competition_discipline_id, competition_id)
        REFERENCES competition_disciplines (id, competition_id)
    )
    """)

    copy_rounds()
  end

  defp rebuild_rounds(:legacy) do
    ddl!("""
    CREATE TABLE rounds_new (
      id INTEGER PRIMARY KEY,
      competition_discipline_id INTEGER NOT NULL,
      competition_id INTEGER NOT NULL,
      number INTEGER NOT NULL CHECK (number > 0),
      name TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'active', 'closed')),
      format TEXT NOT NULL CHECK (format IN ('average_of_five', 'best_of_three')),
      attempt_count INTEGER NOT NULL,
      scheduled_start TEXT,
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK (
        (format = 'average_of_five' AND attempt_count = 5) OR
        (format = 'best_of_three' AND attempt_count = 3)
      ),
      FOREIGN KEY (competition_discipline_id, competition_id)
        REFERENCES competition_disciplines (id, competition_id)
    )
    """)

    copy_rounds()
  end

  defp copy_rounds do
    ddl!("INSERT INTO rounds_new (#{@round_columns}) SELECT #{@round_columns} FROM rounds")

    Enum.each(@rounds_referencing_triggers, fn {name, _create} ->
      ddl!("DROP TRIGGER IF EXISTS #{name}")
    end)

    ddl!("DROP TABLE rounds")
    ddl!("ALTER TABLE rounds_new RENAME TO rounds")

    Enum.each(@rounds_referencing_triggers, fn {_name, create} -> ddl!(create) end)
  end

  # Dropping `rounds` dropped its own guard trigger; both unique indexes and
  # the shrink guard must exist again on the rebuilt table.
  defp recreate_round_objects do
    ddl!(@shrink_guard)

    ddl!("CREATE UNIQUE INDEX rounds_competition_discipline_id_number_index
      ON rounds (competition_discipline_id, number)")

    ddl!("CREATE UNIQUE INDEX rounds_id_competition_discipline_id_index
      ON rounds (id, competition_discipline_id)")
  end

  defp scoring_values(:mo3), do: "('average_of_five', 'best_of_three', 'mean_of_three')"
  defp scoring_values(:legacy), do: "('average_of_five', 'best_of_three')"

  # Every DDL statement runs immediately on the pinned checkout connection via
  # `repo().query!` — the Runner's `execute/1` queue would interleave with the
  # introspection queries and other pooled connections break the rebuild.
  defp ddl!(sql), do: repo().query!(sql, [])

  defp assert_referential_integrity! do
    broken = repo().query!("PRAGMA foreign_key_check", []).rows

    if broken != [] do
      raise "mean_of_three upgrade broke referential integrity: #{inspect(broken, charlists: :as_lists)}"
    end
  end
end
