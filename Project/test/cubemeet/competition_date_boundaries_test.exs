defmodule CubeMeet.CompetitionDateBoundariesTest do
  @moduledoc """
  F5 regression: `starts_at < ends_at` is strict, while
  `registration_deadline <= starts_at` is inclusive — a deadline exactly at
  the start is valid per original spec §7.2.
  """

  use CubeMeet.DataCase, async: false

  alias CubeMeet.Competitions.Competition

  @base %{
    name: "Soutěž",
    location: "Brno",
    capacity: 4,
    starts_at: ~U[2027-01-01 12:00:00Z],
    ends_at: ~U[2027-01-02 18:00:00Z]
  }

  defp changeset(overrides) do
    Competition.draft_changeset(%Competition{}, Map.merge(@base, overrides))
  end

  describe "starts_at / ends_at ordering (strict)" do
    test "starts before ends is valid" do
      assert changeset(%{}).valid?
    end

    test "starts equal to ends is rejected" do
      changeset = changeset(%{ends_at: @base.starts_at})
      refute changeset.valid?
      assert errors_on(changeset).starts_at
    end

    test "starts after ends is rejected" do
      changeset = changeset(%{starts_at: ~U[2027-01-03 12:00:00Z]})
      refute changeset.valid?
      assert errors_on(changeset).starts_at
    end
  end

  describe "registration_deadline / starts_at ordering (inclusive)" do
    test "deadline before start is valid" do
      assert changeset(%{registration_deadline: ~U[2026-12-31 12:00:00Z]}).valid?
    end

    test "deadline exactly at start is valid" do
      assert changeset(%{registration_deadline: @base.starts_at}).valid?
    end

    test "deadline after start is rejected on the deadline field" do
      changeset = changeset(%{registration_deadline: ~U[2027-01-01 12:00:01Z]})
      refute changeset.valid?
      assert errors_on(changeset).registration_deadline
    end

    test "missing dates stay valid in a draft" do
      assert Competition.draft_changeset(%Competition{}, %{
               name: "Koncept",
               location: "Brno",
               capacity: 4
             }).valid?
    end
  end
end
