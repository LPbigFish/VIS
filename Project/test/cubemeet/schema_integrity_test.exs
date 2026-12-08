defmodule CubeMeet.SchemaIntegrityTest do
  @moduledoc """
  Database-boundary integrity tests (spec §8): the DB is the last line of
  defense, so cross-competition links, uniqueness, CHECK rules and the
  append-only audit are rejected even when the application never validates
  them. Composite foreign keys depend on UNIQUE `(id, parent)` pairs on the
  parent tables — verified here by real inserts, both valid and violating.
  """

  use CubeMeet.DataCase, async: false

  import CubeMeet.Fixtures

  alias CubeMeet.Accounts
  alias CubeMeet.Accounts.User
  alias CubeMeet.Competitions.Round
  alias CubeMeet.Registrations.Registration
  alias CubeMeet.Results.{Attempt, AttemptChange, RoundResult}
  alias CubeMeet.Repo

  describe "composite foreign keys keep the graph consistent" do
    test "a full consistent chain inserts successfully" do
      chain = full_chain()

      assert chain.competition.organizer_id == chain.organizer.id
      assert chain.round_result.round_id == chain.round.id
      assert Repo.aggregate(Round, :count) >= 1
    end

    test "a round cannot reference a competition_discipline of another competition" do
      organizer = organizer()
      competition = competition(organizer)
      other_competition = competition(organizer)
      cd = competition_discipline(competition)

      assert_raise Ecto.ConstraintError, ~r/foreign_key/i, fn ->
        round(cd, other_competition)
      end
    end

    test "a participation cannot mix a registration and a discipline from different competitions" do
      organizer = organizer()
      competition_a = competition(organizer)
      competition_b = competition(organizer)
      cd_a = competition_discipline(competition_a)
      registration_b = registration(competition_b, user())

      assert_raise Ecto.ConstraintError, ~r/foreign_key/i, fn ->
        participation(registration_b, cd_a)
      end
    end

    test "a round result cannot mix a participation and a round from different disciplines" do
      organizer = organizer()
      competition = competition(organizer)
      cd_a = competition_discipline(competition)
      cd_b = competition_discipline(competition)
      round_a = round(cd_a, competition)
      registration = registration(competition, user(), status: :approved)
      participation_b = participation(registration, cd_b)

      assert_raise Ecto.ConstraintError, ~r/foreign_key/i, fn ->
        round_result(round_a, participation_b)
      end
    end

    test "a round result cannot reference a round of another competition_discipline" do
      organizer = organizer()
      competition = competition(organizer)
      cd_a = competition_discipline(competition)
      cd_b = competition_discipline(competition)
      round_b = round(cd_b, competition)
      registration = registration(competition, user(), status: :approved)
      participation_a = participation(registration, cd_a)

      assert_raise Ecto.ConstraintError, ~r/foreign_key/i, fn ->
        round_result(round_b, participation_a)
      end
    end

    test "attempts must reference an existing round result" do
      assert_raise Ecto.ConstraintError, ~r/foreign_key/i, fn ->
        attempt(%RoundResult{id: 999_999}, 1)
      end
    end
  end

  describe "uniqueness constraints" do
    test "one registration per competition and user" do
      organizer = organizer()
      competition = competition(organizer)
      competitor = user()
      registration(competition, competitor)

      assert_raise Ecto.ConstraintError,
                   ~r/registrations_competition_id_user_id_index/,
                   fn -> registration(competition, competitor) end
    end

    test "one attempt number per round result" do
      %{round_result: result} = full_chain()

      assert_raise Ecto.ConstraintError,
                   ~r/attempts_round_result_id_attempt_number_index/,
                   fn -> attempt(result, 1) end
    end

    test "recorder assignment uniqueness covers ALL rows, even deactivated ones" do
      %{round: round, organizer: organizer} = full_chain()

      assignment = recorder_assignment(round, organizer, is_active: false)
      refute assignment.is_active

      assert_raise Ecto.ConstraintError,
                   ~r/recorder_assignments_round_id_user_id_index/,
                   fn -> recorder_assignment(round, organizer, is_active: true) end
    end

    test "round numbers are unique within a competition discipline" do
      %{competition: competition, competition_discipline: cd} = full_chain()
      round(cd, competition, number: 2)

      assert_raise Ecto.ConstraintError,
                   ~r/rounds_competition_discipline_id_number_index/,
                   fn -> round(cd, competition, number: 2) end
    end
  end

  describe "CHECK constraints" do
    test "capacity must be positive" do
      organizer = organizer()

      assert_raise Ecto.ConstraintError, ~r/capacity/, fn ->
        competition(organizer, capacity: 0)
      end
    end

    test "starts_at must precede ends_at" do
      organizer = organizer()
      now = DateTime.utc_now(:second)

      assert_raise Ecto.ConstraintError, ~r/starts_at/, fn ->
        competition(organizer,
          starts_at: now,
          ends_at: DateTime.add(now, -1, :second)
        )
      end
    end

    test "registration deadline must not be after the start" do
      organizer = organizer()
      now = DateTime.utc_now(:second)

      assert_raise Ecto.ConstraintError, ~r/registration_deadline/, fn ->
        competition(organizer,
          starts_at: now,
          ends_at: DateTime.add(now, 86_400, :second),
          registration_deadline: DateTime.add(now, 60, :second)
        )
      end
    end

    test "attempt_count must match the round format" do
      %{competition: competition, competition_discipline: cd} = full_chain()

      assert_raise Ecto.ConstraintError, ~r/format/, fn ->
        round(cd, competition, format: :average_of_five, attempt_count: 3)
      end
    end

    test "an :ok attempt needs a positive measured time" do
      %{round_result: result} = full_chain()

      assert_db_rejection("positive integer", fn ->
        attempt(result, 2, status: :ok, time_cs: nil)
      end)

      assert_db_rejection("positive integer", fn ->
        attempt(result, 3, status: :ok, time_cs: 0)
      end)
    end

    test "a :dns attempt must not carry a measured time" do
      %{round_result: result} = full_chain()

      assert_db_rejection("positive integer", fn ->
        attempt(result, 2, status: :dns, time_cs: 1000)
      end)

      assert %{status: :dns} = attempt(result, 2, status: :dns, time_cs: nil)
    end

    test "penalty seconds are limited to 0 and 2" do
      %{round_result: result} = full_chain()

      assert_raise Ecto.ConstraintError, ~r/penalty_seconds/, fn ->
        attempt(result, 2, penalty_seconds: 1)
      end

      assert %{penalty_seconds: 2} = attempt(result, 2, penalty_seconds: 2)
    end

    test "a rejected registration must record a reason" do
      organizer = organizer()
      competition = competition(organizer)

      assert_db_rejection("reason", fn ->
        registration(competition, user(), status: :rejected, rejection_reason: nil)
      end)

      assert_db_rejection("reason", fn ->
        registration(competition, user(), status: :rejected, rejection_reason: "")
      end)
    end

    test "can_organize is stored as a 0/1 boolean" do
      plain = user()
      organizer_user = organizer()

      assert [[0]] = Repo.query!("SELECT can_organize FROM users WHERE id = ?", [plain.id]).rows

      assert [[1]] =
               Repo.query!("SELECT can_organize FROM users WHERE id = ?", [organizer_user.id]).rows
    end
  end

  describe "audit history is append-only" do
    test "attempt_changes cannot be updated or deleted" do
      %{attempt: attempt, organizer: organizer} = full_chain()

      change =
        Repo.insert!(%AttemptChange{
          attempt_id: attempt.id,
          user_id: organizer.id,
          changed_at: DateTime.utc_now(:second),
          change_type: :created,
          previous_values: nil,
          new_values: %{"time_cs" => 1000}
        })

      assert_raise Exqlite.Error, ~r/append-only/, fn ->
        Repo.update_all(
          from(c in AttemptChange, where: c.id == ^change.id),
          set: [reason: "tampered"]
        )
      end

      assert_raise Exqlite.Error, ~r/append-only/, fn ->
        Repo.delete_all(from(c in AttemptChange, where: c.id == ^change.id))
      end

      # A corrected audit row requires a reason at the database boundary.
      assert_db_rejection("reason", fn ->
        Repo.insert!(%AttemptChange{
          attempt_id: attempt.id,
          user_id: organizer.id,
          changed_at: DateTime.utc_now(:second),
          change_type: :corrected,
          reason: nil,
          previous_values: %{"time_cs" => 1000},
          new_values: %{"time_cs" => 1100}
        })
      end)
    end
  end

  describe "F2: audit history resists row replacement" do
    test "INSERT OR REPLACE cannot overwrite an audit row" do
      %{attempt: attempt, organizer: organizer} = full_chain()

      change =
        Repo.insert!(%AttemptChange{
          attempt_id: attempt.id,
          user_id: organizer.id,
          changed_at: DateTime.utc_now(:second),
          change_type: :created,
          new_values: %{"time_cs" => 1000}
        })

      assert_db_rejection("append-only", fn ->
        Repo.query!(
          "INSERT OR REPLACE INTO attempt_changes " <>
            "(id, attempt_id, user_id, changed_at, change_type, new_values) " <>
            "VALUES (#{change.id}, #{change.attempt_id}, #{change.user_id}, " <>
            "'2026-11-30T00:00:00Z', 'created', '{\"time_cs\":9999}')"
        )
      end)

      reloaded = Repo.get!(AttemptChange, change.id)
      assert reloaded.new_values == %{"time_cs" => 1000}
      assert Repo.aggregate(AttemptChange, :count) == 1
    end

    test "changeset-style upsert (ON CONFLICT DO UPDATE) cannot rewrite audit history" do
      %{attempt: attempt, organizer: organizer} = full_chain()

      change =
        Repo.insert!(%AttemptChange{
          attempt_id: attempt.id,
          user_id: organizer.id,
          changed_at: DateTime.utc_now(:second),
          change_type: :created,
          new_values: %{"time_cs" => 1000}
        })

      assert_db_rejection("append-only", fn ->
        Repo.insert!(
          %AttemptChange{
            id: change.id,
            attempt_id: change.attempt_id,
            user_id: change.user_id,
            changed_at: change.changed_at,
            change_type: :created,
            new_values: %{"time_cs" => 42}
          },
          on_conflict: :replace_all,
          conflict_target: :id
        )
      end)

      assert Repo.get!(AttemptChange, change.id).new_values == %{"time_cs" => 1000}
    end
  end

  describe "F3: persisted attempt values" do
    @now "2026-11-30T12:00:00Z"

    test "legitimate Ao5 numbers 1–5 insert, gaps allowed" do
      %{competition: competition, competition_discipline: cd, round: round} = full_chain()
      registration = registration(competition, user(), status: :approved)
      participation = participation(registration, cd)
      result = round_result(round, participation)

      for n <- 1..5 do
        attempt(result, n, time_cs: 900 + n)
      end

      # Missing attempt = absence of a row: 1 and 4 present, 2 absent is fine.
      gap_result = round_result(round, round_result_participation(competition, cd))
      attempt(gap_result, 1)
      attempt(gap_result, 4)
      assert Repo.aggregate(Attempt, :count) >= 7
    end

    defp round_result_participation(competition, cd) do
      registration = registration(competition, user(), status: :approved)
      participation(registration, cd)
    end

    test "Bo3 accepts numbers 1–3 only" do
      %{competition: competition, competition_discipline: cd} = full_chain()
      bo3_round = round(cd, competition, number: 2, format: :best_of_three, attempt_count: 3)
      registration = registration(competition, user(), status: :approved)
      participation = participation(registration, cd)
      result = round_result(bo3_round, participation)

      for n <- 1..3 do
        attempt(result, n)
      end

      assert_db_rejection("attempt_count", fn -> attempt(result, 4) end)
    end

    test "an attempt number above the round attempt_count is rejected" do
      %{round_result: result} = full_chain()
      assert_db_rejection("attempt_count", fn -> attempt(result, 6) end)
    end

    test "fractional, negative and overflowing times are rejected" do
      %{round_result: result} = full_chain()

      assert_db_rejection("positive integer", fn ->
        Repo.query!(
          "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
            "VALUES (#{result.id}, 2, 684.5, 0, 'ok', '#{@now}', '#{@now}')"
        )
      end)

      assert_db_rejection("positive integer", fn ->
        attempt(result, 2, status: :dnf, time_cs: -1)
      end)

      assert_db_rejection("positive integer", fn ->
        Repo.query!(
          "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
            "VALUES (#{result.id}, 2, 10000000000000000000, 0, 'ok', '#{@now}', '#{@now}')"
        )
      end)
    end

    test "non-integer attempt numbers are rejected; penalties cannot stay fractional" do
      %{round_result: result} = full_chain()

      assert_db_rejection("positive integer", fn ->
        Repo.query!(
          "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
            "VALUES (#{result.id}, 2.5, 1000, 0, 'ok', '#{@now}', '#{@now}')"
        )
      end)

      assert_db_rejection("penalty_seconds", fn ->
        Repo.query!(
          "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
            "VALUES (#{result.id}, 2, 1000, 0.5, 'ok', '#{@now}', '#{@now}')"
        )
      end)

      # SQLite converts 0.0 losslessly to integer 0 before storing, so the
      # persisted value is a true integer either way.
      Repo.query!(
        "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
          "VALUES (#{result.id}, 3, 1000, 0.0, 'ok', '#{@now}', '#{@now}')"
      )

      assert [["integer", 0]] =
               Repo.query!(
                 "SELECT typeof(penalty_seconds), penalty_seconds FROM attempts WHERE round_result_id = #{result.id} AND attempt_number = 3"
               ).rows
    end

    test "updates keep the invariants, including result reassignment" do
      %{competition: competition, competition_discipline: cd} = full_chain()
      bo3_round = round(cd, competition, number: 2, format: :best_of_three, attempt_count: 3)
      registration = registration(competition, user(), status: :approved)
      bo3_participation = participation(registration, cd)
      bo3_result = round_result(bo3_round, bo3_participation)

      %{round_result: ao5_result} = full_chain()
      moved = attempt(ao5_result, 5)

      # Reassigning an attempt number 5 to a Bo3 result exceeds its count.
      assert_db_rejection("attempt_count", fn ->
        Repo.update_all(from(a in Attempt, where: a.id == ^moved.id),
          set: [round_result_id: bo3_result.id]
        )
      end)

      # Raising the number beyond the own round's count is rejected.
      assert_db_rejection("attempt_count", fn ->
        Repo.update_all(from(a in Attempt, where: a.id == ^moved.id),
          set: [attempt_number: 6]
        )
      end)

      # A valid renumber within the round succeeds; then fractional updates
      # and NULL time on ok are rejected on UPDATE too.
      {1, _} =
        Repo.update_all(from(a in Attempt, where: a.id == ^moved.id), set: [attempt_number: 4])

      assert_db_rejection("positive integer", fn ->
        Repo.query!("UPDATE attempts SET time_cs = 5.5 WHERE id = #{moved.id}")
      end)

      assert_db_rejection("positive integer", fn ->
        Repo.query!("UPDATE attempts SET time_cs = NULL WHERE id = #{moved.id}")
      end)

      assert_db_rejection("penalty_seconds", fn ->
        Repo.query!("UPDATE attempts SET penalty_seconds = 1.5 WHERE id = #{moved.id}")
      end)

      # A losslessly convertible REAL (2.0) becomes a true integer on write.
      Repo.query!("UPDATE attempts SET penalty_seconds = 2.0 WHERE id = #{moved.id}")

      assert [["integer", 2]] =
               Repo.query!(
                 "SELECT typeof(penalty_seconds), penalty_seconds FROM attempts WHERE id = #{moved.id}"
               ).rows
    end

    test "F3: shrinking a round cannot orphan a higher attempt number" do
      %{competition: competition, competition_discipline: cd, round: round} = full_chain()

      registration = registration(competition, user(), status: :approved)
      participation = participation(registration, cd)
      second_result = round_result(round, participation)
      attempt(second_result, 5)

      # Ao5 → Bo3 with a stored attempt 5 must not leave an invalid state.
      assert_db_rejection("attempt_number", fn ->
        Repo.query!(
          "UPDATE rounds SET format = 'best_of_three', attempt_count = 3 WHERE id = #{round.id}"
        )
      end)

      assert [["average_of_five", 5]] =
               Repo.query!("SELECT format, attempt_count FROM rounds WHERE id = #{round.id}").rows

      # Valid: shrinking a round whose stored numbers all fit.
      small_round = round(cd, competition, number: 2)
      small_registration = registration(competition, user(), status: :approved)
      small_participation = participation(small_registration, cd)
      small_result = round_result(small_round, small_participation)
      attempt(small_result, 2)
      attempt(small_result, 3)

      assert %{num_rows: 1} =
               Repo.query!(
                 "UPDATE rounds SET format = 'best_of_three', attempt_count = 3 WHERE id = #{small_round.id}"
               )
    end

    test "F3: reassigning a result cannot exceed the target round's attempt_count" do
      %{competition: competition, competition_discipline: cd, round: ao5_round} = full_chain()
      bo3_round = round(cd, competition, number: 2, format: :best_of_three, attempt_count: 3)
      registration = registration(competition, user(), status: :approved)
      participation = participation(registration, cd)
      result = round_result(ao5_round, participation)
      attempt(result, 5)

      # Same-discipline Bo3 target with a stored attempt 5 is rejected.
      assert_db_rejection("attempt_number", fn ->
        Repo.query!("UPDATE round_results SET round_id = #{bo3_round.id} WHERE id = #{result.id}")
      end)

      # Valid: all stored numbers fit the target round.
      Repo.query!("DELETE FROM attempts WHERE round_result_id = #{result.id}")
      attempt(result, 2)

      assert %{num_rows: 1} =
               Repo.query!(
                 "UPDATE round_results SET round_id = #{bo3_round.id} WHERE id = #{result.id}"
               )

      assert [[target_round_id]] =
               Repo.query!("SELECT round_id FROM round_results WHERE id = #{result.id}").rows

      assert target_round_id == bo3_round.id
    end

    test "F9: a DNF attempt may omit the measured time" do
      %{round_result: result} = full_chain()

      dnf = attempt(result, 2, status: :dnf, time_cs: nil)
      assert %{status: :dnf, time_cs: nil} = Repo.reload(dnf)

      # The same row stays updatable afterwards (no obsolete strict shape).
      Repo.query!("UPDATE attempts SET updated_at = '#{@now}' WHERE id = #{dnf.id}")

      # A recorded-but-invalid DNF time is still persisted as data only.
      measured = attempt(result, 3, status: :dnf, time_cs: 1000)
      assert %{status: :dnf, time_cs: 1000} = Repo.reload(measured)

      # Changeset agreement: missing DNF time is valid input.
      assert %Ecto.Changeset{valid?: true} =
               Attempt.changeset(%Attempt{}, %{
                 round_result_id: result.id,
                 attempt_number: 4,
                 status: :dnf,
                 time_cs: nil,
                 penalty_seconds: 0
               })
    end

    test "F9: DNF measured time, when present, is still a positive integer" do
      %{round_result: result} = full_chain()

      Enum.each([684.5, -5, 0], fn invalid ->
        assert_db_rejection("positive integer", fn ->
          Repo.query!(
            "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
              "VALUES (#{result.id}, 2, #{invalid}, 0, 'dnf', '#{@now}', '#{@now}')"
          )
        end)

        assert {:error, _changeset} =
                 Repo.insert(
                   Attempt.changeset(%Attempt{}, %{
                     round_result_id: result.id,
                     attempt_number: 2,
                     status: :dnf,
                     time_cs: invalid,
                     penalty_seconds: 0
                   })
                 )
      end)

      assert_db_rejection("positive integer", fn ->
        Repo.query!(
          "INSERT INTO attempts (round_result_id, attempt_number, time_cs, penalty_seconds, status, inserted_at, updated_at) " <>
            "VALUES (#{result.id}, 2, 10000000000000000000, 0, 'dnf', '#{@now}', '#{@now}')"
        )
      end)
    end
  end

  describe "F6: coherent email policy at both boundaries" do
    test "raw padded/uppercased ASCII variants cannot create a duplicate identity" do
      normalized = "canon-#{System.unique_integer([:positive])}@test.cz"

      {:ok, user} = Accounts.create_user(%{name: "A", email: normalized})
      assert user.email == normalized

      bypass_attempts = [
        "  #{String.upcase(normalized)}  ",
        "\t#{String.upcase(normalized)}\n",
        String.upcase(normalized)
      ]

      Enum.each(bypass_attempts, fn bypass ->
        assert_db_rejection("UNIQUE", fn ->
          Repo.query!(
            "INSERT INTO users (name, email, can_organize, inserted_at, updated_at) " <>
              "VALUES ('Bypass', '#{bypass}', 0, '#{@now}', '#{@now}')"
          )
        end)
      end)

      assert Repo.aggregate(User, :count) == 1
    end

    test "non-ASCII email variants are rejected at the DB boundary (demo policy)" do
      normalized = "demo-#{System.unique_integer([:positive])}@test.cz"
      {:ok, _user} = Accounts.create_user(%{name: "A", email: normalized})

      Enum.each(
        ["\u00A0#{normalized}\u00A0", "É-#{normalized}", "#{normalized}ž"],
        fn bypass ->
          assert_db_rejection("printable ASCII", fn ->
            Repo.query!(
              "INSERT INTO users (name, email, can_organize, inserted_at, updated_at) " <>
                "VALUES ('Bypass', '#{bypass}', 0, '#{@now}', '#{@now}')"
            )
          end)
        end
      )

      assert Repo.aggregate(User, :count) == 1
    end
  end

  describe "F7: blank whitespace reasons are rejected" do
    test "rejected registrations require a meaningful reason" do
      organizer = organizer()
      competition = competition(organizer)
      competitor = user()

      Enum.each(["   ", " \t\n ", ""], fn blank ->
        assert_db_rejection("reason", fn ->
          Repo.query!(
            "INSERT INTO registrations (competition_id, user_id, submitted_at, status, rejection_reason, inserted_at, updated_at) " <>
              "VALUES (#{competition.id}, #{competitor.id}, '#{@now}', 'rejected', '#{blank}', '#{@now}', '#{@now}')"
          )
        end)
      end)

      # NULL is also rejected (existing CHECK).
      assert_db_rejection("reason", fn ->
        Repo.query!(
          "INSERT INTO registrations (competition_id, user_id, submitted_at, status, rejection_reason, inserted_at, updated_at) " <>
            "VALUES (#{competition.id}, #{competitor.id}, '#{@now}', 'rejected', NULL, '#{@now}', '#{@now}')"
        )
      end)

      # Meaningful reason persists, including via UPDATE transition.
      registration = registration(competition, competitor)

      {1, _} =
        Repo.update_all(
          from(r in Registration, where: r.id == ^registration.id),
          set: [
            status: :rejected,
            rejection_reason: "Kapacita vyčerpána",
            decided_at: DateTime.utc_now(:second)
          ]
        )

      # F11: the blank-reason UPDATE itself is rejected — asserted against the
      # trigger's RAISE message, not a broad substring echoed in SQL.
      assert_db_rejection("non-blank reason", fn ->
        Repo.query!(
          "UPDATE registrations SET status = 'rejected', rejection_reason = '   ' " <>
            "WHERE id = #{registration.id}"
        )
      end)

      assert %Registration{status: :rejected, rejection_reason: "Kapacita vyčerpána"} =
               Repo.get!(Registration, registration.id)
    end

    test "corrected audit entries require a meaningful reason" do
      %{attempt: attempt, organizer: organizer} = full_chain()

      Enum.each(["   ", "\t\n", ""], fn blank ->
        assert_db_rejection("reason", fn ->
          Repo.insert!(%AttemptChange{
            attempt_id: attempt.id,
            user_id: organizer.id,
            changed_at: DateTime.utc_now(:second),
            change_type: :corrected,
            reason: blank,
            previous_values: %{"time_cs" => 1000},
            new_values: %{"time_cs" => 1100}
          })
        end)
      end)

      assert %{reason: reason} =
               Repo.insert!(%AttemptChange{
                 attempt_id: attempt.id,
                 user_id: organizer.id,
                 changed_at: DateTime.utc_now(:second),
                 change_type: :corrected,
                 reason: "Chybně zapsaný čas, oprava dle protokolu",
                 previous_values: %{"time_cs" => 1000},
                 new_values: %{"time_cs" => 1100}
               })

      assert String.trim(reason) != ""
    end
  end

  defp assert_db_rejection(expected_message, fun) do
    try do
      fun.()
      raise ExUnit.AssertionError, message: "expected DB rejection: #{expected_message}"
    rescue
      e in [Exqlite.Error, Ecto.ConstraintError] ->
        assert Exception.message(e) =~ expected_message,
               "unexpected DB error: #{Exception.message(e)}"
    end
  end

  defp recorder_assignment(round, user, attrs) do
    defaults = %{
      round_id: round.id,
      user_id: user.id,
      assigned_at: DateTime.utc_now(:second),
      is_active: true
    }

    Repo.insert!(
      struct(CubeMeet.Competitions.RecorderAssignment, Map.merge(defaults, Map.new(attrs)))
    )
  end
end
