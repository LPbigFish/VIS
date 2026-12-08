defmodule CubeMeet.Repo.Migrations.FoundationIntegrityCorrections do
  @moduledoc """
  T2C corrections (verifier findings F2–F7), safe for both fresh and
  already-created T2 databases: this migration only ADDS triggers and one
  expression index, so upgrading an existing database needs no table
  rebuilds and cannot damage data.

  - attempts: `time_cs` must be typeof integer (positive) or NULL exactly
    per status, `attempt_number` a positive integer, and attempt numbers
    must fit the parent round's `attempt_count` (covers INSERT and UPDATE,
    including reassignment between results).
  - attempt_changes: INSERT with an existing id (the row-replacement part
    of `INSERT OR REPLACE`, whose implicit DELETE does not fire our delete
    trigger while `recursive_triggers` is off) is rejected.
  - attempt_changes / registrations: rejection and correction reasons must
    be non-blank (whitespace-only counts as blank).
  - user_tokens: `expires_at` is required (missing expiry must not be
    persistable).
  - users: canonical (case-folded, whitespace-trimmed) email uniqueness
    enforced at the DB boundary in addition to the literal `email` index.
    SQLite `lower()` folds ASCII only — application code remains the
    Unicode-normalizing path; documented limitation.
  """

  use Ecto.Migration

  @blank "' ' || char(9) || char(10) || char(13)"

  def up do
    # F3: attempt time/number shape.
    execute("""
    CREATE TRIGGER attempts_time_shape_insert BEFORE INSERT ON attempts
    WHEN NOT (
      (NEW.status = 'dns' AND NEW.time_cs IS NULL) OR
      (NEW.status IN ('ok', 'dnf') AND typeof(NEW.time_cs) = 'integer' AND NEW.time_cs > 0)
    )
    BEGIN SELECT RAISE(ABORT, 'attempts.time_cs must be a positive integer or NULL only for dns'); END
    """)

    execute("""
    CREATE TRIGGER attempts_time_shape_update BEFORE UPDATE ON attempts
    WHEN NOT (
      (NEW.status = 'dns' AND NEW.time_cs IS NULL) OR
      (NEW.status IN ('ok', 'dnf') AND typeof(NEW.time_cs) = 'integer' AND NEW.time_cs > 0)
    )
    BEGIN SELECT RAISE(ABORT, 'attempts.time_cs must be a positive integer or NULL only for dns'); END
    """)

    execute("""
    CREATE TRIGGER attempts_number_shape_insert BEFORE INSERT ON attempts
    WHEN typeof(NEW.attempt_number) <> 'integer' OR NEW.attempt_number < 1
    BEGIN SELECT RAISE(ABORT, 'attempts.attempt_number must be a positive integer'); END
    """)

    execute("""
    CREATE TRIGGER attempts_number_shape_update BEFORE UPDATE ON attempts
    WHEN typeof(NEW.attempt_number) <> 'integer' OR NEW.attempt_number < 1
    BEGIN SELECT RAISE(ABORT, 'attempts.attempt_number must be a positive integer'); END
    """)

    # F3: attempt number must fit the parent round's attempt_count.
    execute("""
    CREATE TRIGGER attempts_number_within_round_insert BEFORE INSERT ON attempts
    WHEN EXISTS (
      SELECT 1 FROM round_results rr JOIN rounds r ON r.id = rr.round_id
      WHERE rr.id = NEW.round_result_id AND NEW.attempt_number > r.attempt_count
    )
    BEGIN SELECT RAISE(ABORT, 'attempts.attempt_number exceeds the round attempt_count'); END
    """)

    execute("""
    CREATE TRIGGER attempts_number_within_round_update BEFORE UPDATE OF round_result_id, attempt_number ON attempts
    WHEN EXISTS (
      SELECT 1 FROM round_results rr JOIN rounds r ON r.id = rr.round_id
      WHERE rr.id = NEW.round_result_id AND NEW.attempt_number > r.attempt_count
    )
    BEGIN SELECT RAISE(ABORT, 'attempts.attempt_number exceeds the round attempt_count'); END
    """)

    # F3: SQLite numeric affinity would otherwise let a REAL 0.0 satisfy
    # the IN (0, 2) CHECK.
    execute("""
    CREATE TRIGGER attempts_penalty_shape_insert BEFORE INSERT ON attempts
    WHEN typeof(NEW.penalty_seconds) <> 'integer'
    BEGIN SELECT RAISE(ABORT, 'attempts.penalty_seconds must be an integer'); END
    """)

    execute("""
    CREATE TRIGGER attempts_penalty_shape_update BEFORE UPDATE OF penalty_seconds ON attempts
    WHEN typeof(NEW.penalty_seconds) <> 'integer'
    BEGIN SELECT RAISE(ABORT, 'attempts.penalty_seconds must be an integer'); END
    """)

    # F2: reject INSERT with an existing id — this is exactly the row
    # replacement performed by `INSERT OR REPLACE` (its implicit DELETE
    # bypasses the delete trigger while recursive_triggers is off). The
    # guard fires before the conflicting row is deleted, so REPLACE is
    # aborted for every connection.
    execute("""
    CREATE TRIGGER attempt_changes_no_replace BEFORE INSERT ON attempt_changes
    WHEN NEW.id IN (SELECT id FROM attempt_changes)
    BEGIN SELECT RAISE(ABORT, 'attempt_changes is append-only'); END
    """)

    # F7: meaningful reasons.
    execute("""
    CREATE TRIGGER registrations_rejection_reason_insert BEFORE INSERT ON registrations
    WHEN NEW.status = 'rejected'
      AND (NEW.rejection_reason IS NULL
           OR length(trim(NEW.rejection_reason, #{@blank})) = 0)
    BEGIN SELECT RAISE(ABORT, 'rejected registrations require a non-blank reason'); END
    """)

    execute("""
    CREATE TRIGGER registrations_rejection_reason_update BEFORE UPDATE OF status, rejection_reason ON registrations
    WHEN NEW.status = 'rejected'
      AND (NEW.rejection_reason IS NULL
           OR length(trim(NEW.rejection_reason, #{@blank})) = 0)
    BEGIN SELECT RAISE(ABORT, 'rejected registrations require a non-blank reason'); END
    """)

    execute("""
    CREATE TRIGGER attempt_changes_corrected_reason_insert BEFORE INSERT ON attempt_changes
    WHEN NEW.change_type = 'corrected'
      AND (NEW.reason IS NULL OR length(trim(NEW.reason, #{@blank})) = 0)
    BEGIN SELECT RAISE(ABORT, 'corrected attempt_changes require a non-blank reason'); END
    """)

    # F4: expiry is mandatory for every persisted token.
    execute("""
    CREATE TRIGGER user_tokens_required_expiry_insert BEFORE INSERT ON user_tokens
    WHEN NEW.expires_at IS NULL
    BEGIN SELECT RAISE(ABORT, 'user_tokens.expires_at is required'); END
    """)

    execute("""
    CREATE TRIGGER user_tokens_required_expiry_update BEFORE UPDATE OF expires_at ON user_tokens
    WHEN NEW.expires_at IS NULL
    BEGIN SELECT RAISE(ABORT, 'user_tokens.expires_at is required'); END
    """)

    # F6: canonical email uniqueness (defense in depth alongside the
    # literal index and the changeset normalization).
    execute("""
    CREATE UNIQUE INDEX users_canonical_email_index
      ON users (lower(trim(email, #{@blank})))
    """)
  end

  def down do
    Enum.each(
      ~w(users_canonical_email_index),
      &execute("DROP INDEX IF EXISTS #{&1}")
    )

    Enum.each(
      ~w(user_tokens_required_expiry_update user_tokens_required_expiry_insert
         attempts_penalty_shape_update attempts_penalty_shape_insert
         attempt_changes_corrected_reason_insert registrations_rejection_reason_update
         registrations_rejection_reason_insert attempt_changes_no_replace
         attempts_number_within_round_update attempts_number_within_round_insert
         attempts_number_shape_update attempts_number_shape_insert
         attempts_time_shape_update attempts_time_shape_insert),
      &execute("DROP TRIGGER IF EXISTS #{&1}")
    )
  end
end
