defmodule CubeMeet.Repo.Migrations.CreateCubeMeetSchema do
  @moduledoc """
  Initial CubeMeet schema (spec §7–§8) for SQLite.

  Written as explicit SQL because SQLite requires composite foreign keys and
  CHECK constraints to be part of the table definition. The key integrity
  mechanism: "bridge" rows carry a denormalized `competition_id` (or
  `competition_discipline_id`) covered by a UNIQUE `(id, parent)` index, which
  lets child tables bind two foreign keys to the same pair — making a
  cross-competition participation, a cross-discipline round result, or a
  round/discipline mismatch impossible at the database boundary.

  `attempt_changes` is append-only, enforced by RAISE(ABORT) triggers.
  Timestamps are TEXT (ISO 8601, as written by the ecto_sqlite3 adapter for
  `:utc_datetime`), booleans are 0/1 integers, JSON maps are TEXT.
  """

  use Ecto.Migration

  def up do
    execute("""
    CREATE TABLE users (
      id INTEGER PRIMARY KEY,
      name TEXT NOT NULL,
      email TEXT NOT NULL,
      hashed_password TEXT NOT NULL,
      can_organize INTEGER NOT NULL DEFAULT 0 CHECK (can_organize IN (0, 1)),
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    """)

    execute("CREATE UNIQUE INDEX users_email_index ON users (email)")

    execute("""
    CREATE TABLE user_tokens (
      id INTEGER PRIMARY KEY,
      user_id INTEGER NOT NULL REFERENCES users (id) ON DELETE CASCADE,
      token TEXT NOT NULL,
      context TEXT NOT NULL,
      expires_at TEXT,
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    """)

    execute("CREATE UNIQUE INDEX user_tokens_token_index ON user_tokens (token)")
    execute("CREATE INDEX user_tokens_user_id_index ON user_tokens (user_id)")

    execute("""
    CREATE TABLE disciplines (
      id INTEGER PRIMARY KEY,
      name TEXT NOT NULL,
      puzzle_type TEXT NOT NULL,
      scoring_method TEXT NOT NULL CHECK (scoring_method IN ('average_of_five', 'best_of_three')),
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    """)

    execute("CREATE UNIQUE INDEX disciplines_name_index ON disciplines (name)")

    execute("""
    CREATE TABLE competitions (
      id INTEGER PRIMARY KEY,
      organizer_id INTEGER NOT NULL REFERENCES users (id),
      name TEXT NOT NULL,
      location TEXT NOT NULL,
      starts_at TEXT,
      ends_at TEXT,
      registration_deadline TEXT,
      capacity INTEGER NOT NULL CHECK (capacity > 0),
      status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'published', 'running', 'closed')),
      data_version INTEGER NOT NULL DEFAULT 1 CHECK (data_version > 0),
      published_at TEXT,
      results_published_at TEXT,
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK (starts_at IS NULL OR ends_at IS NULL OR starts_at < ends_at),
      CHECK (registration_deadline IS NULL OR starts_at IS NULL OR registration_deadline <= starts_at)
    )
    """)

    execute(
      "CREATE INDEX competitions_organizer_id_status_index ON competitions (organizer_id, status)"
    )

    execute("""
    CREATE TABLE competition_disciplines (
      id INTEGER PRIMARY KEY,
      competition_id INTEGER NOT NULL REFERENCES competitions (id),
      discipline_id INTEGER NOT NULL REFERENCES disciplines (id),
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    """)

    execute("""
    CREATE UNIQUE INDEX competition_disciplines_competition_id_discipline_id_index
      ON competition_disciplines (competition_id, discipline_id)
    """)

    execute("""
    CREATE UNIQUE INDEX competition_disciplines_id_competition_id_index
      ON competition_disciplines (id, competition_id)
    """)

    execute("""
    CREATE TABLE rounds (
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

    execute("""
    CREATE UNIQUE INDEX rounds_competition_discipline_id_number_index
      ON rounds (competition_discipline_id, number)
    """)

    execute("""
    CREATE UNIQUE INDEX rounds_id_competition_discipline_id_index
      ON rounds (id, competition_discipline_id)
    """)

    execute("""
    CREATE TABLE registrations (
      id INTEGER PRIMARY KEY,
      competition_id INTEGER NOT NULL REFERENCES competitions (id),
      user_id INTEGER NOT NULL REFERENCES users (id),
      submitted_at TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected', 'cancelled')),
      rejection_reason TEXT,
      decided_at TEXT,
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK (status <> 'rejected' OR (rejection_reason IS NOT NULL AND rejection_reason <> ''))
    )
    """)

    execute("""
    CREATE UNIQUE INDEX registrations_competition_id_user_id_index
      ON registrations (competition_id, user_id)
    """)

    execute("""
    CREATE UNIQUE INDEX registrations_id_competition_id_index
      ON registrations (id, competition_id)
    """)

    execute(
      "CREATE INDEX registrations_competition_id_status_index ON registrations (competition_id, status)"
    )

    execute("""
    CREATE TABLE discipline_participations (
      id INTEGER PRIMARY KEY,
      registration_id INTEGER NOT NULL,
      competition_discipline_id INTEGER NOT NULL,
      competition_id INTEGER NOT NULL,
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      FOREIGN KEY (registration_id, competition_id)
        REFERENCES registrations (id, competition_id),
      FOREIGN KEY (competition_discipline_id, competition_id)
        REFERENCES competition_disciplines (id, competition_id)
    )
    """)

    execute("""
    CREATE UNIQUE INDEX discipline_participations_registration_id_competition_discipline_id_index
      ON discipline_participations (registration_id, competition_discipline_id)
    """)

    execute("""
    CREATE UNIQUE INDEX discipline_participations_id_competition_discipline_id_index
      ON discipline_participations (id, competition_discipline_id)
    """)

    execute("""
    CREATE TABLE round_results (
      id INTEGER PRIMARY KEY,
      discipline_participation_id INTEGER NOT NULL,
      round_id INTEGER NOT NULL,
      competition_discipline_id INTEGER NOT NULL,
      best_time_cs INTEGER,
      average_time_cs INTEGER,
      ranking INTEGER,
      result_status TEXT NOT NULL DEFAULT 'pending' CHECK (result_status IN ('pending', 'in_progress', 'complete', 'dnf', 'dns')),
      calculation_version INTEGER NOT NULL DEFAULT 1 CHECK (calculation_version > 0),
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      FOREIGN KEY (discipline_participation_id, competition_discipline_id)
        REFERENCES discipline_participations (id, competition_discipline_id),
      FOREIGN KEY (round_id, competition_discipline_id)
        REFERENCES rounds (id, competition_discipline_id)
    )
    """)

    execute("""
    CREATE UNIQUE INDEX round_results_round_id_discipline_participation_id_index
      ON round_results (round_id, discipline_participation_id)
    """)

    execute("""
    CREATE TABLE attempts (
      id INTEGER PRIMARY KEY,
      round_result_id INTEGER NOT NULL REFERENCES round_results (id),
      attempt_number INTEGER NOT NULL CHECK (attempt_number > 0),
      time_cs INTEGER,
      penalty_seconds INTEGER NOT NULL DEFAULT 0 CHECK (penalty_seconds IN (0, 2)),
      status TEXT NOT NULL CHECK (status IN ('ok', 'dnf', 'dns')),
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      CHECK (status <> 'ok' OR (time_cs IS NOT NULL AND time_cs > 0)),
      CHECK (status <> 'dns' OR time_cs IS NULL)
    )
    """)

    execute("""
    CREATE UNIQUE INDEX attempts_round_result_id_attempt_number_index
      ON attempts (round_result_id, attempt_number)
    """)

    execute("""
    CREATE TABLE attempt_changes (
      id INTEGER PRIMARY KEY,
      attempt_id INTEGER NOT NULL REFERENCES attempts (id),
      user_id INTEGER NOT NULL REFERENCES users (id),
      changed_at TEXT NOT NULL,
      change_type TEXT NOT NULL CHECK (change_type IN ('created', 'corrected')),
      reason TEXT,
      previous_values TEXT,
      new_values TEXT,
      CHECK (change_type <> 'corrected' OR (reason IS NOT NULL AND reason <> ''))
    )
    """)

    execute(
      "CREATE INDEX attempt_changes_attempt_id_changed_at_index ON attempt_changes (attempt_id, changed_at)"
    )

    execute("""
    CREATE TRIGGER attempt_changes_no_update BEFORE UPDATE ON attempt_changes
    BEGIN SELECT RAISE(ABORT, 'attempt_changes is append-only'); END
    """)

    execute("""
    CREATE TRIGGER attempt_changes_no_delete BEFORE DELETE ON attempt_changes
    BEGIN SELECT RAISE(ABORT, 'attempt_changes is append-only'); END
    """)

    execute("""
    CREATE TABLE recorder_assignments (
      id INTEGER PRIMARY KEY,
      round_id INTEGER NOT NULL REFERENCES rounds (id),
      user_id INTEGER NOT NULL REFERENCES users (id),
      assigned_at TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
      inserted_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    """)

    execute("""
    CREATE UNIQUE INDEX recorder_assignments_round_id_user_id_index
      ON recorder_assignments (round_id, user_id)
    """)
  end

  def down do
    execute("DROP TRIGGER IF EXISTS attempt_changes_no_delete")
    execute("DROP TRIGGER IF EXISTS attempt_changes_no_update")

    Enum.each(
      ~w(recorder_assignments attempt_changes attempts round_results
         discipline_participations registrations rounds competition_disciplines
         competitions disciplines user_tokens users),
      &execute("DROP TABLE IF EXISTS #{&1}")
    )
  end
end
