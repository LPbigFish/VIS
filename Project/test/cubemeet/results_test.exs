defmodule CubeMeet.ResultsTest do
  @moduledoc """
  UC04 (record_attempt), UC09 (correct_attempt) and the UC08 round
  lifecycle/recorder assignments through the public facades: authorization
  (active recorder assignment vs. ownership), state gates, duplicate and
  bad inputs, audit before/after, recalculation/re-ranking, atomic version
  bumps and post-commit events.
  """

  use CubeMeet.DataCase, async: false

  import Ecto.Query

  alias CubeMeet.{Competitions, Fixtures, Registrations, Results}
  alias CubeMeet.Competitions.{Competition, Round}
  alias CubeMeet.Registrations.{DisciplineParticipation, Registration}
  alias CubeMeet.Results.{Attempt, AttemptChange, RoundResult}
  alias CubeMeet.Repo

  setup do
    organizer = Fixtures.organizer()
    recorder = Fixtures.user()

    %{organizer: organizer, recorder: recorder}
  end

  defp published(organizer, overrides \\ []) do
    d = Fixtures.discipline()

    attrs =
      Fixtures.valid_competition_attrs()
      |> Map.merge(Map.new(overrides))
      |> Map.put(:discipline_ids, [d.id])

    {:ok, competition} = Competitions.create_competition(organizer, attrs)
    {:ok, competition} = Competitions.publish_competition(organizer, competition.id)

    round = Repo.one!(from(r in Round, where: r.competition_id == ^competition.id))

    ids =
      CubeMeet.Competitions.CompetitionQuery.offered(competition.id)
      |> Repo.all()
      |> Enum.map(& &1.id)

    %{competition: competition, round: round, offered_ids: ids}
  end

  defp approve_participant(organizer, competition, offered_ids) do
    user = Fixtures.user()
    {:ok, _} = Registrations.submit_registration(user, competition.id, offered_ids)

    registration = Repo.get_by!(Registration, competition_id: competition.id, user_id: user.id)
    {:ok, _} = Registrations.approve_registration(organizer, registration.id)

    participation =
      Repo.one!(from(p in DisciplineParticipation, where: p.registration_id == ^registration.id))

    %{user: user, participation: participation}
  end

  defp started_round(organizer, recorder, capacity \\ 4) do
    %{competition: competition, round: round, offered_ids: ids} =
      published(organizer, capacity: capacity)

    participant = approve_participant(organizer, competition, ids)
    {:ok, _} = Competitions.assign_recorder(organizer, round.id, recorder.id)
    {:ok, _} = Competitions.start_round(organizer, round.id)

    round_result =
      Repo.one!(from(rr in RoundResult, where: rr.round_id == ^round.id, limit: 1))

    %{
      competition: competition,
      round: round,
      round_result: round_result,
      participant: participant,
      offered_ids: ids
    }
  end

  defp subscribe_topics(competition_id, round_id) do
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{competition_id}")
    Phoenix.PubSub.subscribe(CubeMeet.PubSub, "round:#{round_id}")
  end

  # -- UC08: round lifecycle ------------------------------------------------------

  describe "start_round/2 (UC08)" do
    test "starts atomically: results for approved participants, running, version, events", %{
      organizer: organizer,
      recorder: recorder
    } do
      %{competition: competition, round: round, offered_ids: ids} =
        published(organizer, capacity: 4)

      approve_participant(organizer, competition, ids)
      approve_participant(organizer, competition, ids)
      {:ok, _} = Competitions.assign_recorder(organizer, round.id, recorder.id)
      version_before = Repo.reload!(competition).data_version
      subscribe_topics(competition.id, round.id)

      assert {:ok, started} = Competitions.start_round(organizer, round.id)
      assert started.status == :active

      assert Repo.reload!(competition).status == :running
      version = Repo.reload!(competition).data_version
      assert version == version_before + 1
      assert length(Repo.all(from(rr in RoundResult, where: rr.round_id == ^round.id))) == 2

      data = %{competition_id: competition.id, round_id: round.id, data_version: version}
      assert_received {:round_started, ^data}
      assert_received {:round_started, ^data}
    end

    test "pending registrations must be decided first", %{organizer: organizer} do
      %{competition: competition, round: round, offered_ids: ids} = published(organizer)
      {:ok, _} = Registrations.submit_registration(Fixtures.user(), competition.id, ids)

      assert {:error, :pending_registrations} = Competitions.start_round(organizer, round.id)

      registration = Repo.get_by!(Registration, competition_id: competition.id)
      {:ok, _} = Registrations.reject_registration(organizer, registration.id, "neúčastní se")

      assert {:ok, _} = Competitions.start_round(organizer, round.id)
    end

    test "owner-only, scheduled-only, closed competitions never start", %{organizer: organizer} do
      %{competition: competition, round: round, offered_ids: ids} = published(organizer)
      approve_participant(organizer, competition, ids)

      assert {:error, :forbidden} = Competitions.start_round(Fixtures.user(), round.id)
      assert {:ok, _} = Competitions.start_round(organizer, round.id)
      assert {:error, :round_not_scheduled} = Competitions.start_round(organizer, round.id)

      # a closed competition's round cannot (re)start — fixture-built state
      closed = Fixtures.competition(organizer, status: :closed)
      cd = Fixtures.competition_discipline(closed)
      closed_round = Fixtures.round(cd, closed, status: :scheduled)

      assert {:error, :competition_closed} = Competitions.start_round(organizer, closed_round.id)
      assert ids
    end

    test "draft competitions cannot start: rejected before any write, zero events", %{
      organizer: organizer
    } do
      draft = Fixtures.competition(organizer, status: :draft)
      cd = Fixtures.competition_discipline(draft)
      round = Fixtures.round(cd, draft, status: :scheduled)

      Phoenix.PubSub.subscribe(CubeMeet.PubSub, "competition:#{draft.id}")
      Phoenix.PubSub.subscribe(CubeMeet.PubSub, "round:#{round.id}")

      assert {:error, :competition_not_open} = Competitions.start_round(organizer, round.id)

      assert Repo.reload!(draft).status == :draft
      assert Repo.reload!(draft).data_version == 1
      assert Repo.reload!(round).status == :scheduled
      assert Repo.all(from(rr in RoundResult, where: rr.round_id == ^round.id)) == []
      refute_received {:round_started, _}
    end

    test "a next scheduled round starts while the competition is already running", %{
      organizer: organizer
    } do
      d1 = Fixtures.discipline()
      d2 = Fixtures.discipline()

      attrs =
        Fixtures.valid_competition_attrs()
        |> Map.put(:discipline_ids, [d1.id, d2.id])

      {:ok, competition} = Competitions.create_competition(organizer, attrs)
      {:ok, competition} = Competitions.publish_competition(organizer, competition.id)

      [round1, round2] = Repo.all(from(r in Round, where: r.competition_id == ^competition.id))

      assert {:ok, _} = Competitions.start_round(organizer, round1.id)
      assert Repo.reload!(competition).status == :running

      assert {:ok, started} = Competitions.start_round(organizer, round2.id)
      assert started.status == :active
    end
  end

  describe "close_round/2 and reopen_round/2 (UC08/UC09)" do
    test "close is complete-only, reopen bumps version again", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)
      subscribe_topics(ctx.competition.id, ctx.round.id)

      assert {:error, :round_incomplete} = Competitions.close_round(organizer, ctx.round.id)

      for number <- 1..5 do
        assert {:ok, _} =
                 Results.record_attempt(recorder, ctx.round_result.id, %{
                   attempt_number: number,
                   time_cs: 700 + number,
                   status: :ok
                 })
      end

      version_before = Repo.reload!(ctx.competition).data_version
      assert {:ok, closed} = Competitions.close_round(organizer, ctx.round.id)
      assert closed.status == :closed
      version = Repo.reload!(ctx.competition).data_version
      assert version == version_before + 1

      assert_received {:round_closed, %{data_version: ^version}}
      assert_received {:round_closed, %{data_version: ^version}}

      assert {:error, :round_not_active} = Competitions.close_round(organizer, ctx.round.id)

      assert {:error, :round_not_active} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 5,
                 status: :ok,
                 time_cs: 700
               })

      assert {:ok, reopened} = Competitions.reopen_round(organizer, ctx.round.id)
      assert reopened.status == :active
      reopened_version = Repo.reload!(ctx.competition).data_version
      assert reopened_version == version + 1
      assert_received {:round_reopened, %{data_version: ^reopened_version}}
    end

    test "an absent expected result blocks close without status/version/event changes", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)
      subscribe_topics(ctx.competition.id, ctx.round.id)

      # The only expected participant's result disappears (fixture-level
      # deletion in the rolled-back sandbox transaction).
      Repo.delete!(ctx.round_result)
      version_before = Repo.reload!(ctx.competition).data_version

      assert {:error, :round_incomplete} = Competitions.close_round(organizer, ctx.round.id)

      assert Repo.reload!(ctx.round).status == :active
      assert Repo.reload!(ctx.competition).data_version == version_before
      refute_received {:round_closed, _}
    end

    test "one missing result among multiple complete expected participants blocks close", %{
      organizer: organizer,
      recorder: recorder
    } do
      %{competition: competition, round: round, offered_ids: ids} =
        published(organizer, capacity: 2)

      approve_participant(organizer, competition, ids)
      approve_participant(organizer, competition, ids)
      {:ok, _} = Competitions.assign_recorder(organizer, round.id, recorder.id)
      {:ok, _} = Competitions.start_round(organizer, round.id)

      [result_a, result_b] =
        Repo.all(
          from(rr in RoundResult,
            where: rr.round_id == ^round.id,
            join: p in DisciplineParticipation,
            on: p.id == rr.discipline_participation_id,
            order_by: [asc: p.id],
            select: rr
          )
        )

      for number <- 1..5 do
        {:ok, _} =
          Results.record_attempt(recorder, result_a.id, %{
            attempt_number: number,
            time_cs: 700,
            status: :ok
          })
      end

      # B's expected result is absent although A completed fully.
      Repo.delete!(result_b)
      assert {:error, :round_incomplete} = Competitions.close_round(organizer, round.id)
      assert Repo.reload!(round).status == :active
    end

    test "a rejected participant's decided result cannot substitute for an absent expected one",
         %{
           organizer: organizer,
           recorder: recorder
         } do
      %{competition: competition, round: round, offered_ids: ids} =
        published(organizer, capacity: 2)

      approved = approve_participant(organizer, competition, ids)

      # A rejected registration of the same competition discipline still has
      # its participation row (created at submission).
      rejected = Fixtures.user()
      {:ok, _} = Registrations.submit_registration(rejected, competition.id, ids)

      rejected_registration =
        Repo.get_by!(Registration, competition_id: competition.id, user_id: rejected.id)

      {:ok, _} =
        Registrations.reject_registration(organizer, rejected_registration.id, "neúčastní se")

      rejected_participation =
        Repo.one!(
          from(p in DisciplineParticipation,
            where: p.registration_id == ^rejected_registration.id
          )
        )

      {:ok, _} = Competitions.assign_recorder(organizer, round.id, recorder.id)
      {:ok, _} = Competitions.start_round(organizer, round.id)

      # Identity swap: the approved participant loses its (still pending,
      # attempt-less) result while the rejected participant gains a decided
      # one — equal totals, wrong owner.
      round_result = Repo.one!(from(rr in RoundResult, where: rr.round_id == ^round.id, limit: 1))
      Repo.delete!(round_result)
      Fixtures.round_result(round, rejected_participation, result_status: :complete)

      subscribe_topics(competition.id, round.id)
      version_before = Repo.reload!(competition).data_version

      assert {:error, :round_incomplete} = Competitions.close_round(organizer, round.id)

      assert Repo.reload!(round).status == :active
      assert Repo.reload!(competition).data_version == version_before
      refute_received {:round_closed, _}
      assert approved
    end

    test "reopen is forbidden after final competition close (fixture state)", %{
      organizer: organizer
    } do
      closed = Fixtures.competition(organizer, status: :closed)
      cd = Fixtures.competition_discipline(closed)
      round = Fixtures.round(cd, closed, status: :closed)

      assert {:error, :competition_closed} = Competitions.reopen_round(organizer, round.id)
    end
  end

  describe "recorder assignments (R14)" do
    test "owner-only, unique per round/user, reactivation, no cross-permissions", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)
      competitor = Fixtures.user()

      # recorder (non-owner) cannot organize; organizer (unassigned) cannot record
      assert {:error, :forbidden} = Competitions.start_round(recorder, ctx.round.id)

      assert {:error, :not_recorder} =
               Results.record_attempt(organizer, ctx.round_result.id, %{
                 attempt_number: 1,
                 status: :ok,
                 time_cs: 700
               })

      assert {:error, :forbidden} =
               Competitions.assign_recorder(competitor, ctx.round.id, competitor.id)

      assert {:error, :not_found} = Competitions.assign_recorder(organizer, ctx.round.id, 987_654)

      # assign → active; revoke → inactive blocks recording; re-assign → same row again
      {:ok, assignment} = Competitions.assign_recorder(organizer, ctx.round.id, recorder.id)

      assert Repo.aggregate(
               from(a in "recorder_assignments", where: a.round_id == ^ctx.round.id),
               :count
             ) == 1

      {:ok, _} = Competitions.revoke_recorder(organizer, ctx.round.id, recorder.id)

      assert {:error, :not_recorder} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 1,
                 status: :ok,
                 time_cs: 700
               })

      {:ok, reactivated} = Competitions.assign_recorder(organizer, ctx.round.id, recorder.id)
      assert reactivated.id == assignment.id

      assert Repo.aggregate(
               from(a in "recorder_assignments", where: a.round_id == ^ctx.round.id),
               :count
             ) == 1

      assert {:ok, _} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 1,
                 status: :ok,
                 time_cs: 700
               })
    end

    test "closed rounds cannot gain new recorders", %{organizer: organizer, recorder: recorder} do
      ctx = started_round(organizer, recorder)

      for number <- 1..5 do
        {:ok, _} =
          Results.record_attempt(recorder, ctx.round_result.id, %{
            attempt_number: number,
            time_cs: 700,
            status: :ok
          })
      end

      {:ok, _} = Competitions.close_round(organizer, ctx.round.id)

      assert {:error, :round_closed} =
               Competitions.assign_recorder(organizer, ctx.round.id, Fixtures.user().id)
    end
  end

  # -- UC04: record_attempt ---------------------------------------------------------

  describe "record_attempt/3 (UC04)" do
    test "records, audits, recalculates, re-ranks, bumps version, broadcasts", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)
      subscribe_topics(ctx.competition.id, ctx.round.id)

      assert {:ok, attempt} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 1,
                 time_cs: 684,
                 penalty_seconds: 2,
                 status: :ok
               })

      assert attempt.time_cs == 684
      assert attempt.penalty_seconds == 2

      audit = Repo.one!(from(c in AttemptChange, where: c.attempt_id == ^attempt.id))
      assert audit.change_type == :created
      assert audit.user_id == recorder.id
      assert audit.new_values["time_cs"] == 684

      result = Repo.reload!(ctx.round_result)
      assert result.best_time_cs == 884
      assert result.result_status == :in_progress
      assert result.ranking == nil

      version = Repo.reload!(ctx.competition).data_version

      assert_received {:attempt_recorded,
                       %{
                         attempt_id: id,
                         attempt_number: 1,
                         round_result_id: rr,
                         data_version: ^version
                       }}

      assert id == attempt.id and rr == ctx.round_result.id
      assert_received {:results_updated, %{competition_id: cid, data_version: ^version}}
      assert cid == ctx.competition.id
    end

    test "five valid attempts complete the result and rank it", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)

      for number <- 1..5 do
        assert {:ok, _} =
                 Results.record_attempt(recorder, ctx.round_result.id, %{
                   attempt_number: number,
                   time_cs: 600 + number * 100,
                   status: :ok
                 })
      end

      result = Repo.reload!(ctx.round_result)
      assert result.result_status == :complete
      # attempts 700,800,900,1000,1100 → middle 800,900,1000 → 900; best 700
      assert result.average_time_cs == 900
      assert result.best_time_cs == 700
      assert result.ranking == 1
    end

    test "re-ranks the round as another competitor completes", %{
      organizer: organizer,
      recorder: recorder
    } do
      %{competition: competition, round: round, offered_ids: ids} =
        published(organizer, capacity: 2)

      approve_participant(organizer, competition, ids)
      approve_participant(organizer, competition, ids)
      {:ok, _} = Competitions.assign_recorder(organizer, round.id, recorder.id)
      {:ok, _} = Competitions.start_round(organizer, round.id)

      [result_a, result_b] =
        Repo.all(
          from(rr in RoundResult,
            where: rr.round_id == ^round.id,
            join: p in DisciplineParticipation,
            on: p.id == rr.discipline_participation_id,
            order_by: [asc: p.id],
            select: rr
          )
        )

      for number <- 1..5,
          do:
            {:ok, _} =
              Results.record_attempt(recorder, result_a.id, %{
                attempt_number: number,
                time_cs: 800,
                status: :ok
              })

      assert Repo.reload!(result_a).ranking == 1

      # B is incomplete until the fifth attempt: no definitive rank, then 1st.
      for number <- 1..4,
          do:
            {:ok, _} =
              Results.record_attempt(recorder, result_b.id, %{
                attempt_number: number,
                time_cs: 700,
                status: :ok
              })

      assert Repo.reload!(result_b).ranking == nil
      assert Repo.reload!(result_a).ranking == 1

      {:ok, _} =
        Results.record_attempt(recorder, result_b.id, %{
          attempt_number: 5,
          time_cs: 700,
          status: :ok
        })

      assert Repo.reload!(result_b).ranking == 1
      assert Repo.reload!(result_a).ranking == 2
    end

    test "duplicate attempt numbers are rejected without any write", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)
      version = Repo.reload!(ctx.competition).data_version

      assert {:ok, _} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 1,
                 time_cs: 700,
                 status: :ok
               })

      assert {:error, :attempt_exists} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 1,
                 time_cs: 800,
                 status: :ok
               })

      assert Repo.aggregate(
               from(a in Attempt, where: a.round_result_id == ^ctx.round_result.id),
               :count
             ) == 1

      assert Repo.reload!(ctx.competition).data_version == version + 1
    end

    test "normalized duplicates return bounded errors with zero side effects", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)
      subscribe_topics(ctx.competition.id, ctx.round.id)

      assert {:ok, attempt} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 1,
                 time_cs: 684,
                 status: :ok
               })

      # Drain the successful record's events before asserting the duplicates
      # emit none.
      assert_received {:attempt_recorded, _}
      assert_received {:results_updated, _}

      result_before = Repo.reload!(ctx.round_result)
      version_before = Repo.reload!(ctx.competition).data_version

      # atom-key string value and uniform string-key string value — both
      # normalize to the same cast attempt number as the stored one.
      assert {:error, :attempt_exists} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: "1",
                 time_cs: 999,
                 status: :ok
               })

      assert {:error, :attempt_exists} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 "attempt_number" => "1",
                 "time_cs" => 999,
                 "status" => "ok"
               })

      assert Repo.reload!(attempt).time_cs == 684

      assert Repo.aggregate(
               from(a in Attempt, where: a.round_result_id == ^ctx.round_result.id),
               :count
             ) == 1

      assert Repo.aggregate(from(c in AttemptChange, where: c.attempt_id == ^attempt.id), :count) ==
               1

      result_after = Repo.reload!(ctx.round_result)
      assert result_after.best_time_cs == result_before.best_time_cs
      assert result_after.average_time_cs == result_before.average_time_cs
      assert result_after.ranking == result_before.ranking
      assert result_after.calculation_version == result_before.calculation_version
      assert Repo.reload!(ctx.competition).data_version == version_before

      refute_received {:attempt_recorded, _}
      refute_received {:results_updated, _}
    end

    test "malformed attempt numbers return validation errors, never crash", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)
      version_before = Repo.reload!(ctx.competition).data_version

      assert {:error, changeset} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: "abc",
                 time_cs: 700,
                 status: :ok
               })

      assert %{attempt_number: [_]} = errors_on(changeset)

      assert {:error, changeset} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 "attempt_number" => 0,
                 "time_cs" => 700,
                 "status" => "ok"
               })

      assert %{attempt_number: [_]} = errors_on(changeset)

      assert {:error, changeset} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 6,
                 time_cs: 700,
                 status: :ok
               })

      assert %{attempt_number: [_]} = errors_on(changeset)

      assert Repo.aggregate(
               from(a in Attempt, where: a.round_result_id == ^ctx.round_result.id),
               :count
             ) == 0

      assert Repo.reload!(ctx.competition).data_version == version_before
    end

    test "bad inputs are rejected by the changeset boundary", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)

      assert {:error, changeset} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 6,
                 time_cs: 700,
                 status: :ok
               })

      assert %{attempt_number: [_]} = errors_on(changeset)

      assert {:error, changeset} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 0,
                 time_cs: 700,
                 status: :ok
               })

      assert %{attempt_number: [_]} = errors_on(changeset)

      assert {:error, changeset} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 1,
                 status: :ok
               })

      assert %{time_cs: [_]} = errors_on(changeset)

      assert {:error, changeset} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 1,
                 time_cs: 700,
                 status: :ok,
                 penalty_seconds: 1
               })

      assert %{penalty_seconds: [_]} = errors_on(changeset)

      # DNS cannot carry a measured time — it is forced to nil
      assert {:ok, dns} =
               Results.record_attempt(recorder, ctx.round_result.id, %{
                 attempt_number: 2,
                 time_cs: 555,
                 status: :dns
               })

      assert dns.time_cs == nil
    end

    test "authorization: canonical actor needs an active assignment for THIS round", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)
      outsider = Fixtures.user()

      # unknown result, forged capability on an unassigned id, plain outsider
      assert {:error, :not_found} =
               Results.record_attempt(recorder, 987_654, %{
                 attempt_number: 1,
                 status: :ok,
                 time_cs: 700
               })

      assert {:error, :not_recorder} =
               Results.record_attempt(%{outsider | can_organize: true}, ctx.round_result.id, %{
                 attempt_number: 1,
                 status: :ok,
                 time_cs: 700
               })

      assert {:error, :not_recorder} =
               Results.record_attempt(outsider, ctx.round_result.id, %{
                 attempt_number: 1,
                 status: :ok,
                 time_cs: 700
               })

      # the assigned recorder's capability fields are irrelevant (id decides)
      assert {:ok, _} =
               Results.record_attempt(%{recorder | can_organize: false}, ctx.round_result.id, %{
                 attempt_number: 1,
                 status: :ok,
                 time_cs: 700
               })

      # selecting the assigned recorder's id acts with the stored assignment
      assert {:ok, _} =
               Results.record_attempt(
                 %{outsider | id: recorder.id, can_organize: false},
                 ctx.round_result.id,
                 %{
                   attempt_number: 2,
                   status: :ok,
                   time_cs: 700
                 }
               )

      assert {:error, :invalid_actor} =
               Results.record_attempt(nil, ctx.round_result.id, %{
                 attempt_number: 3,
                 status: :ok,
                 time_cs: 700
               })
    end

    test "round must be active and competition running; participation must be approved", %{
      organizer: organizer
    } do
      # approved participation missing → defensive state check (fixture-built)
      competition = Fixtures.competition(organizer, status: :running)
      cd = Fixtures.competition_discipline(competition)
      round = Fixtures.round(cd, competition, status: :active)
      pending_user = Fixtures.user()
      registration = Fixtures.registration(competition, pending_user, status: :pending)
      participation = Fixtures.participation(registration, cd)
      round_result = Fixtures.round_result(round, participation)
      {:ok, _} = Competitions.assign_recorder(organizer, round.id, organizer.id)

      assert {:error, :participation_not_approved} =
               Results.record_attempt(organizer, round_result.id, %{
                 attempt_number: 1,
                 status: :ok,
                 time_cs: 700
               })
    end

    test "scheduled rounds do not accept attempts (fixture-built pending result)", %{
      organizer: organizer,
      recorder: recorder
    } do
      competition = Fixtures.competition(organizer, status: :published)
      cd = Fixtures.competition_discipline(competition)
      round = Fixtures.round(cd, competition, status: :scheduled)
      user = Fixtures.user()
      registration = Fixtures.registration(competition, user, status: :approved)
      participation = Fixtures.participation(registration, cd)
      round_result = Fixtures.round_result(round, participation)
      {:ok, _} = Competitions.assign_recorder(organizer, round.id, recorder.id)

      assert {:error, :round_not_active} =
               Results.record_attempt(recorder, round_result.id, %{
                 attempt_number: 1,
                 status: :ok,
                 time_cs: 700
               })
    end
  end

  # -- UC09: correct_attempt ----------------------------------------------------------

  describe "correct_attempt/4 (UC09)" do
    test "corrects in place with before/after audit, reason and recalculation", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)
      subscribe_topics(ctx.competition.id, ctx.round.id)

      {:ok, attempt} =
        Results.record_attempt(recorder, ctx.round_result.id, %{
          attempt_number: 1,
          time_cs: 684,
          status: :ok
        })

      version_before = Repo.reload!(ctx.competition).data_version

      assert {:ok, corrected} =
               Results.correct_attempt(
                 recorder,
                 attempt.id,
                 %{time_cs: 700, attempt_number: 5},
                 "Chybný zápis času"
               )

      assert corrected.time_cs == 700
      assert corrected.attempt_number == 1

      audit =
        Repo.one!(
          from(c in AttemptChange,
            where: c.attempt_id == ^attempt.id and c.change_type == :corrected
          )
        )

      assert audit.previous_values["time_cs"] == 684
      assert audit.new_values["time_cs"] == 700
      assert audit.reason == "Chybný zápis času"
      assert audit.user_id == recorder.id

      result = Repo.reload!(ctx.round_result)
      assert result.best_time_cs == 700

      version_after = Repo.reload!(ctx.competition).data_version
      assert version_after == version_before + 1

      assert_received {:attempt_corrected, %{attempt_id: id, data_version: ^version_after}}
      assert id == attempt.id
      assert_received {:results_updated, %{data_version: ^version_after}}
    end

    test "requires a non-blank reason, an active assignment and an active round", %{
      organizer: organizer,
      recorder: recorder
    } do
      ctx = started_round(organizer, recorder)

      {:ok, attempt} =
        Results.record_attempt(recorder, ctx.round_result.id, %{
          attempt_number: 1,
          time_cs: 684,
          status: :ok
        })

      assert {:error, :invalid_reason} =
               Results.correct_attempt(recorder, attempt.id, %{time_cs: 700}, "   ")

      assert {:error, :invalid_reason} =
               Results.correct_attempt(recorder, attempt.id, %{time_cs: 700}, nil)

      assert {:error, :not_found} =
               Results.correct_attempt(recorder, 987_654, %{time_cs: 700}, "x")

      assert {:error, :not_recorder} =
               Results.correct_attempt(Fixtures.user(), attempt.id, %{time_cs: 700}, "x")

      for number <- 2..5 do
        {:ok, _} =
          Results.record_attempt(recorder, ctx.round_result.id, %{
            attempt_number: number,
            time_cs: 700,
            status: :ok
          })
      end

      {:ok, _} = Competitions.close_round(organizer, ctx.round.id)

      assert {:error, :round_not_active} =
               Results.correct_attempt(recorder, attempt.id, %{time_cs: 700}, "po uzavření")
    end
  end
end
