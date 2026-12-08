defmodule CubeMeet.ScoringTest do
  @moduledoc """
  Pure scoring rules (UC11, §11) — no database, cache or PubSub: the six
  mandatory computation cases, effective times/penalties, integer rounding,
  DNF/DNS handling, ties 1,2,2,4, incomplete unranked, the documented
  invalid-after-valid order, and the typed strategy selection.
  """

  use ExUnit.Case, async: true

  alias CubeMeet.Results.{
    Attempt,
    Ranking,
    RankingStrategy,
    RoundResult,
    Strategies.AverageOfFive,
    Strategies.BestOfThree,
    Strategies.MeanOfThree
  }

  defp ok(number, time_cs, penalty \\ 0),
    do: %Attempt{attempt_number: number, status: :ok, time_cs: time_cs, penalty_seconds: penalty}

  defp dnf(number, time_cs \\ nil),
    do: %Attempt{attempt_number: number, status: :dnf, time_cs: time_cs}

  defp dns(number), do: %Attempt{attempt_number: number, status: :dns, time_cs: nil}

  defp result(status, average, best, id \\ 1),
    do: %RoundResult{id: id, result_status: status, average_time_cs: average, best_time_cs: best}

  defp recalc(attempts, format \\ :average_of_five) do
    {:ok, recalculated} =
      RoundResult.recalculate(%RoundResult{}, attempts, RankingStrategy.for_format(format))

    recalculated
  end

  # -- mandatory computation table (§19) ----------------------------------------

  test "6,7,8,9,10 → Ao5 = 8.00 (800 cs)" do
    assert recalc([ok(1, 600), ok(2, 700), ok(3, 800), ok(4, 900), ok(5, 1000)]).average_time_cs ==
             800
  end

  test "6,7,8,9,DNF → Ao5 = 8.00 (one invalid trimmed as the worst)" do
    recalculated = recalc([ok(1, 600), ok(2, 700), ok(3, 800), ok(4, 900), dnf(5, 500)])
    assert recalculated.average_time_cs == 800
    assert recalculated.result_status == :complete
  end

  test "6,7,8,DNF,DNF → DNF (two invalids)" do
    recalculated = recalc([ok(1, 600), ok(2, 700), ok(3, 800), dnf(4), dnf(5)])
    assert recalculated.average_time_cs == nil
    assert recalculated.result_status == :dnf
  end

  test "6,7,8,9 → incomplete, never DNF" do
    assert {:error, :incomplete} =
             AverageOfFive.calculate([ok(1, 600), ok(2, 700), ok(3, 800), ok(4, 900)])

    recalculated = recalc([ok(1, 600), ok(2, 700), ok(3, 800), ok(4, 900)])
    assert recalculated.result_status == :in_progress
    assert recalculated.average_time_cs == nil
  end

  test "6 s + 2 s penalty → effective 8 s (800 cs)" do
    assert Attempt.effective_time(ok(1, 600, 2)) == 800
    assert recalc([ok(1, 600, 2), dnf(2), dnf(3), dnf(4), dnf(5)]).best_time_cs == 800
  end

  test "Bo3 6,7,DNF → best = 6.00 (600 cs)" do
    recalculated = recalc([ok(1, 600), ok(2, 700), dnf(3)], :best_of_three)
    assert recalculated.best_time_cs == 600
    assert recalculated.result_status == :complete
    assert recalculated.average_time_cs == nil
  end

  # -- effective time / DNF / DNS -------------------------------------------------

  test "DNF's recorded measured time is never a valid time" do
    assert Attempt.effective_time(dnf(1, 590)) == :invalid

    # Even a measured 5.90 DNF cannot beat the 6.00 valid single.
    recalculated = recalc([ok(1, 600), ok(2, 700), ok(3, 800), ok(4, 900), dnf(5, 590)])
    assert recalculated.best_time_cs == 600
    assert recalculated.average_time_cs == 800
  end

  test "DNS carries no measured time and counts as invalid" do
    assert Attempt.effective_time(dns(1)) == :invalid

    assert Attempt.correction_changeset(dns(1), %{status: :dns, time_cs: 555}).changes[:time_cs]
           |> is_nil()
  end

  test "five DNS means the competitor did not start" do
    recalculated = recalc([dns(1), dns(2), dns(3), dns(4), dns(5)])
    assert recalculated.result_status == :dns
    assert recalculated.best_time_cs == nil
  end

  test "DNS mixed with valid attempts makes the average invalid (DNF)" do
    recalculated = recalc([ok(1, 600), ok(2, 700), dns(3), dns(4), ok(5, 800)])
    assert recalculated.result_status == :dnf
  end

  test "Bo3 without any valid attempt is invalid" do
    assert recalc([dnf(1), dnf(2), dnf(3)], :best_of_three).result_status == :dnf
    assert recalc([dns(1), dns(2), dns(3)], :best_of_three).result_status == :dns
  end

  test "Ao5 rounding to the nearest centisecond with integer arithmetic" do
    # middle 700+801+801 = 2302 → 767.33… → 767
    recalculated = recalc([ok(1, 600), ok(2, 700), ok(3, 801), ok(4, 801), ok(5, 900)])
    assert recalculated.average_time_cs == 767

    # middle 701+801+901 = 2403 → exactly 801
    assert recalc([ok(1, 601), ok(2, 701), ok(3, 801), ok(4, 901), ok(5, 1001)]).average_time_cs ==
             801
  end

  # -- ranking ----------------------------------------------------------------------

  test "shared ranking 1,2,2,4 for equal results" do
    results = [
      result(:complete, 900, 600, 1),
      result(:complete, 800, 600, 2),
      result(:complete, 800, 600, 3),
      result(:complete, 700, 600, 4)
    ]

    assert Ranking.rank(results, AverageOfFive) == [{1, 4}, {2, 2}, {3, 2}, {4, 1}]
  end

  test "invalid results rank after valid ones; incomplete get no rank" do
    results = [
      result(:complete, 800, 600, 1),
      result(:dnf, nil, 600, 2),
      result(:in_progress, nil, 700, 3),
      result(:complete, 900, 600, 4),
      result(:pending, nil, nil, 5)
    ]

    # valid 800 → 1, valid 900 → 2; DNF follows valids → 3; incomplete → nil
    assert Ranking.rank(results, AverageOfFive) == [
             {1, 1},
             {2, 3},
             {3, nil},
             {4, 2},
             {5, nil}
           ]
  end

  test "Bo3 ranks by best single" do
    results = [result(:complete, nil, 700, 1), result(:complete, nil, 600, 2)]

    assert Ranking.rank(results, BestOfThree) == [{1, 2}, {2, 1}]
  end

  # -- typed strategy selection and domain helpers -----------------------------------

  test "strategy is selected by a static format mapping" do
    assert RankingStrategy.for_format(:average_of_five) == AverageOfFive
    assert RankingStrategy.for_format(:best_of_three) == BestOfThree
    assert RankingStrategy.for_format(:mean_of_three) == MeanOfThree
  end

  # -- Mean of Three (6×6×6 scoped amendment) ----------------------------------

  test "Mo3 12,15,18 s → mean 15.00 (15000 cs), best 12.00 — not Bo3's best" do
    recalculated = recalc([ok(1, 12_000), ok(2, 15_000), ok(3, 18_000)], :mean_of_three)

    assert recalculated.average_time_cs == 15_000
    assert recalculated.best_time_cs == 12_000
    assert recalculated.result_status == :complete
  end

  test "Mo3 averages ALL three with penalties — no trimming" do
    # 900+200=1100, 1200, 1500 → 3800/3 = 1266.67 → 1267
    recalculated = recalc([ok(1, 900, 2), ok(2, 1200), ok(3, 1500)], :mean_of_three)
    assert recalculated.average_time_cs == 1267
    assert recalculated.best_time_cs == 1100
  end

  test "Mo3 integer rounding both directions (thirds, never halves)" do
    # 1000+1000+1001 = 3001 → 1000.33… → 1000 (down)
    assert recalc([ok(1, 1000), ok(2, 1000), ok(3, 1001)], :mean_of_three).average_time_cs == 1000

    # 1000+1001+1001 = 3002 → 1000.67… → 1001 (up)
    assert recalc([ok(1, 1000), ok(2, 1001), ok(3, 1001)], :mean_of_three).average_time_cs == 1001
  end

  test "Mo3 with fewer than three attempts is incomplete, never DNF" do
    assert {:error, :incomplete} = MeanOfThree.calculate([ok(1, 1000), ok(2, 1100)])

    recalculated = recalc([ok(1, 1000), ok(2, 1100)], :mean_of_three)
    assert recalculated.result_status == :in_progress
    assert recalculated.average_time_cs == nil
  end

  test "Mo3: any DNF/DNS invalidates the mean; measured DNF time ignored" do
    recalculated = recalc([ok(1, 600), ok(2, 700), dnf(3, 500)], :mean_of_three)
    assert recalculated.result_status == :dnf
    assert recalculated.average_time_cs == nil
    assert recalculated.best_time_cs == 600

    assert recalc([ok(1, 600), ok(2, 700), dns(3)], :mean_of_three).result_status == :dnf
  end

  test "Mo3 all three DNS → DNS without any time" do
    recalculated = recalc([dns(1), dns(2), dns(3)], :mean_of_three)
    assert recalculated.result_status == :dns
    assert recalculated.best_time_cs == nil
    assert recalculated.average_time_cs == nil
  end

  test "Mo3 ranks by mean then best, shared ranks for equal keys" do
    results = [
      result(:complete, 15_000, 12_000, 1),
      result(:complete, 15_000, 13_000, 2),
      result(:complete, 15_000, 12_000, 3),
      result(:dnf, nil, 14_000, 4)
    ]

    # equal mean ties break on best single; the tie group shares rank 1 and the
    # next group skips to 3 (1, 1, 3, 4), invalid last
    assert Ranking.rank(results, MeanOfThree) == [{1, 1}, {2, 3}, {3, 1}, {4, 4}]
  end

  test "Mo3 rounds derive their attempt count from the format" do
    alias CubeMeet.Competitions.Round

    assert Round.attempt_count_for(:mean_of_three) == 3
  end

  test "recording is possible only in an active round" do
    alias CubeMeet.Competitions.Round

    assert Round.can_record?(%Round{status: :active})
    refute Round.can_record?(%Round{status: :scheduled})
    refute Round.can_record?(%Round{status: :closed})
  end

  test "correction changesets never change the attempt number" do
    attempt = ok(2, 684)
    changeset = Attempt.correction_changeset(attempt, %{attempt_number: 5, time_cs: 700})

    assert changeset.changes[:attempt_number] == nil
    assert changeset.changes[:time_cs] == 700
    assert Ecto.Changeset.get_field(changeset, :attempt_number) == 2
  end

  test "field validation mirrors the database constraints" do
    # :ok requires a positive integer time
    assert %{time_cs: [_]} =
             errors_on(Attempt.correction_changeset(ok(1, 684), %{status: :ok, time_cs: nil}))

    # :dns must not carry one — the value is forced to nil
    dns_forced = Attempt.correction_changeset(ok(1, 684), %{status: :dns, time_cs: 500})
    assert Ecto.Changeset.get_field(dns_forced, :time_cs) == nil

    # penalties are 0 or 2
    assert %{penalty_seconds: [_]} =
             errors_on(Attempt.correction_changeset(ok(1, 684), %{penalty_seconds: 1}))

    # attempt numbers are bounded by the round format when recording
    changeset =
      Attempt.recording_changeset(
        %Attempt{round_result_id: 1},
        %{attempt_number: 6, status: :ok, time_cs: 700},
        5
      )

    assert %{attempt_number: [_]} = errors_on(changeset)
  end

  defp errors_on(changeset), do: errors_on_map(changeset)

  defp errors_on_map(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
  end
end
