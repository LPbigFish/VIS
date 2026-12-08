defmodule CubeMeet.Repo.Migrations.AuthRemovalAndAttemptGuards do
  @moduledoc """
  T2D corrections (assignment amendment AM3 + verifier findings F3/F6/F9/F10).

  - AM3 auth removal: `user_tokens` and `users.hashed_password` are dropped.
    Credential data is never silently discarded — the preflight aborts while
    any token row exists or any user still carries a nonempty password hash,
    listing affected ids (never hash values) and the explicit retirement
    option. Business/audit rows and user ids are untouched.
  - F9: a DNF attempt may omit the measured time (NULL) or keep a positive
    integer one (ignored by scoring); `ok` still requires a positive integer
    and `dns` must have none — fractional/negative/overflow values stay
    rejected. Replaces the stricter T2C `attempts_time_shape_*` triggers.
  - F3: the attempt-number-vs-`attempt_count` invariant is guarded on parent
    mutations too — shrinking a round's `attempt_count` (Ao5→Bo3) or moving a
    result to a round with fewer attempts is rejected, not only writes to
    `attempts`.
  - F6: emails are demo printable-ASCII by policy (no email login remains);
    DB triggers enforce the same policy on raw writes, so the canonical
    `lower(trim(email))` index agrees with Elixir normalization on every
    supported value.
  - F10: a non-destructive preflight identifies surviving-invariant violations
    in existing rows (table + ids) and aborts before changing anything; the
    migration runs in a transaction, so an abort leaves data and version
    intact. No auto-repair, especially of append-only audit.
  """

  use Ecto.Migration

  @blank "' ' || char(9) || char(10) || char(13)"

  def up do
    preflight!()

    # AM3: auth-only structures. Indexes drop with the table.
    execute("DROP TRIGGER IF EXISTS user_tokens_required_expiry_update")
    execute("DROP TRIGGER IF EXISTS user_tokens_required_expiry_insert")
    execute("DROP TABLE IF EXISTS user_tokens")
    execute("ALTER TABLE users DROP COLUMN hashed_password")

    # F9: DNF measured time is optional (NULL or positive integer); ignored
    # by scoring, never an absent attempt and never a DNS.
    execute("DROP TRIGGER attempts_time_shape_insert")
    execute("DROP TRIGGER attempts_time_shape_update")

    Enum.each(~w(insert update), fn action ->
      execute("""
      CREATE TRIGGER attempts_time_shape_#{action} BEFORE #{String.upcase(action)} ON attempts
      WHEN NOT (
        (NEW.status = 'ok' AND typeof(NEW.time_cs) = 'integer' AND NEW.time_cs > 0) OR
        (NEW.status = 'dnf' AND
          (NEW.time_cs IS NULL OR (typeof(NEW.time_cs) = 'integer' AND NEW.time_cs > 0))) OR
        (NEW.status = 'dns' AND NEW.time_cs IS NULL)
      )
      BEGIN SELECT RAISE(ABORT, 'attempts.time_cs must be a positive integer, or NULL for dns and dnf'); END
      """)
    end)

    # F3: parent mutations cannot invalidate stored attempt numbers.
    execute("""
    CREATE TRIGGER rounds_attempt_count_shrink_guard BEFORE UPDATE OF attempt_count ON rounds
    WHEN EXISTS (
      SELECT 1 FROM round_results rr JOIN attempts a ON a.round_result_id = rr.id
      WHERE rr.round_id = NEW.id AND a.attempt_number > NEW.attempt_count
    )
    BEGIN SELECT RAISE(ABORT, 'rounds.attempt_count cannot shrink below an existing attempts.attempt_number'); END
    """)

    execute("""
    CREATE TRIGGER round_results_round_move_guard BEFORE UPDATE OF round_id ON round_results
    WHEN EXISTS (
      SELECT 1 FROM attempts a JOIN rounds r ON r.id = NEW.round_id
      WHERE a.round_result_id = NEW.id AND a.attempt_number > r.attempt_count
    )
    BEGIN SELECT RAISE(ABORT, 'round_results.round_id cannot move to a round whose attempt_count is below a stored attempts.attempt_number'); END
    """)

    # F6: demo printable-ASCII email policy enforced at the DB boundary too
    # (after whitespace trim, so padded ASCII variants still normalize to the
    # canonical index; Unicode variants are rejected instead of colliding).
    execute("""
    CREATE TRIGGER users_ascii_email_insert BEFORE INSERT ON users
    WHEN trim(NEW.email, #{@blank}) GLOB '*[^ -~]*'
    BEGIN SELECT RAISE(ABORT, 'users.email must be printable ASCII (demo policy)'); END
    """)

    execute("""
    CREATE TRIGGER users_ascii_email_update BEFORE UPDATE OF email ON users
    WHEN trim(NEW.email, #{@blank}) GLOB '*[^ -~]*'
    BEGIN SELECT RAISE(ABORT, 'users.email must be printable ASCII (demo policy)'); END
    """)
  end

  def down do
    Enum.each(
      ~w(users_ascii_email_update users_ascii_email_insert
         round_results_round_move_guard rounds_attempt_count_shrink_guard),
      &execute("DROP TRIGGER IF EXISTS #{&1}")
    )

    # Restore the strict T2C time shape on the way back.
    execute("DROP TRIGGER IF EXISTS attempts_time_shape_insert")
    execute("DROP TRIGGER IF EXISTS attempts_time_shape_update")

    Enum.each(~w(insert update), fn action ->
      execute("""
      CREATE TRIGGER attempts_time_shape_#{action} BEFORE #{String.upcase(action)} ON attempts
      WHEN NOT (
        (NEW.status = 'dns' AND NEW.time_cs IS NULL) OR
        (NEW.status IN ('ok', 'dnf') AND typeof(NEW.time_cs) = 'integer' AND NEW.time_cs > 0)
      )
      BEGIN SELECT RAISE(ABORT, 'attempts.time_cs must be a positive integer or NULL only for dns'); END
      """)
    end)

    execute("ALTER TABLE users ADD COLUMN hashed_password TEXT NOT NULL DEFAULT ''")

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

    # shortcut: restored hashes/tokens are empty placeholders — nonempty
    # legacy hashes are retired explicitly before the forward migration, so
    # only empty values ever reach this DROP and cannot be reconstructed.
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
  end

  # F10: report incompatible legacy rows (table + ids) and block the upgrade
  # instead of silently declaring the database corrected. Nothing is deleted
  # or repaired; the transaction abort keeps data and version intact.
  defp preflight! do
    checks = [
      {"attempts.time_cs shape",
       "SELECT id FROM attempts WHERE NOT (" <>
         "(status = 'ok' AND typeof(time_cs) = 'integer' AND time_cs > 0) OR " <>
         "(status = 'dnf' AND (time_cs IS NULL OR (typeof(time_cs) = 'integer' AND time_cs > 0))) OR " <>
         "(status = 'dns' AND time_cs IS NULL))"},
      {"attempts.attempt_number shape",
       "SELECT id FROM attempts WHERE typeof(attempt_number) <> 'integer' OR attempt_number < 1"},
      {"attempts.attempt_number beyond parent rounds.attempt_count",
       "SELECT a.id FROM attempts a JOIN round_results rr ON rr.id = a.round_result_id " <>
         "JOIN rounds r ON r.id = rr.round_id WHERE a.attempt_number > r.attempt_count"},
      {"registrations blank rejection_reason",
       "SELECT id FROM registrations WHERE status = 'rejected' " <>
         "AND (rejection_reason IS NULL OR length(trim(rejection_reason, #{@blank})) = 0)"},
      {"attempt_changes blank corrected reason",
       "SELECT id FROM attempt_changes WHERE change_type = 'corrected' " <>
         "AND (reason IS NULL OR length(trim(reason, #{@blank})) = 0)"},
      {"users non-printable-ASCII email",
       "SELECT id FROM users WHERE trim(email, #{@blank}) GLOB '*[^ -~]*'"}
    ]

    Enum.each(checks, fn {label, sql} ->
      ids = repo().query!(sql, []).rows |> List.flatten()

      if ids != [] do
        raise "Migration blocked — #{label}: affected ids #{inspect(ids, charlists: :as_lists)}; " <>
                "resolve these legacy rows explicitly (upgrade is non-destructive, nothing changed)"
      end
    end)

    count = repo().query!("SELECT COUNT(*) FROM user_tokens", []).rows |> hd() |> hd()

    if count > 0 do
      raise "Migration blocked — user_tokens still holds #{count} persisted token row(s); " <>
              "auth removal never silently discards credential data. Safe option: archive then " <>
              "DELETE FROM user_tokens explicitly, then re-run the migration"
    end

    # F13: the column DROP below is irreversible, so legacy hashes must be
    # explicitly retired (archived, then blanked) by the operator first.
    # Only ids and counts are reported — hash values are never printed.
    hash_ids =
      repo().query!(
        "SELECT id FROM users WHERE hashed_password IS NOT NULL AND length(hashed_password) > 0",
        []
      ).rows
      |> List.flatten()

    if hash_ids != [] do
      raise "Migration blocked — users.hashed_password still holds #{length(hash_ids)} nonempty " <>
              "legacy password hash(es) for user ids #{inspect(hash_ids, charlists: :as_lists)}; auth removal never " <>
              "silently discards credential data. Safe option: archive a backup, then explicitly " <>
              "retire the values (set hashed_password = '' for these users), and re-run the migration"
    end
  end
end
