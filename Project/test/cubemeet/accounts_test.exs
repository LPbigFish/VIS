defmodule CubeMeet.AccountsTest do
  @moduledoc """
  Demo-user foundation (assignment amendment AM3: no authentication): trusted
  provisioning, actor lookup/list for explicit demo actor selection, and the
  rule that selection can never grant privileges the stored row lacks.
  """

  use CubeMeet.DataCase, async: false

  alias CubeMeet.Accounts

  @valid_attrs %{name: "Jan Soutěžící", email: "  Jan@Test.CZ  "}

  describe "create_user/1 (trusted provisioning)" do
    test "creates a demo user with a normalized email" do
      {:ok, user} = Accounts.create_user(@valid_attrs)

      assert user.email == "jan@test.cz"
      assert user.name == "Jan Soutěžící"
      refute user.can_organize
    end

    test "is the only way to grant can_organize (seeds/demo tooling)" do
      {:ok, organizer} =
        Accounts.create_user(
          Map.merge(@valid_attrs, %{email: "organizer@test.cz", can_organize: true})
        )

      assert organizer.can_organize
      assert Accounts.serialize_user(organizer).can_organize
    end

    test "rejects invalid emails and missing name" do
      assert {:error, changeset} = Accounts.create_user(%{@valid_attrs | email: "no-at-sign"})
      assert errors_on(changeset).email

      assert {:error, changeset} =
               Accounts.create_user(%{@valid_attrs | email: "unicode-é@example.cz"})

      assert errors_on(changeset).email

      assert {:error, changeset} = Accounts.create_user(%{@valid_attrs | name: nil})
      assert errors_on(changeset).name
    end

    test "rejects duplicate email regardless of case or surrounding whitespace" do
      Accounts.create_user(@valid_attrs)

      assert {:error, changeset} = Accounts.create_user(@valid_attrs)
      assert "has already been taken" in errors_on(changeset).email

      assert {:error, _} = Accounts.create_user(%{@valid_attrs | email: "JAN@test.cz"})
    end
  end

  describe "actor selection resolves real DB records" do
    test "get_user!/1 returns the stored row with stored capabilities" do
      plain = elem(Accounts.create_user(@valid_attrs), 1)

      # Selection input carries no privilege fields: capabilities come from
      # the DB row, so a plain demo user can never be escalated by id lookup.
      assert %Accounts.User{} = selected = Accounts.get_user!(plain.id)
      refute selected.can_organize
      assert selected.email == plain.email
    end

    test "get_user!/1 raises on an unknown actor id" do
      assert_raise Ecto.NoResultsError, fn -> Accounts.get_user!(999_999) end
    end

    test "get_user_by_email/1 normalizes the input" do
      {:ok, user} = Accounts.create_user(@valid_attrs)

      assert Accounts.get_user_by_email("JAN@TEST.CZ ").id == user.id
      assert Accounts.get_user_by_email("neexistuje@test.cz") == nil
    end

    test "list_users/0 returns the switcher list ordered by id" do
      first = elem(Accounts.create_user(@valid_attrs), 1)
      second = elem(Accounts.create_user(%{@valid_attrs | email: "druha@test.cz"}), 1)

      assert Accounts.list_users() |> Enum.map(& &1.id) == [first.id, second.id]
    end
  end

  describe "serialize_user/1" do
    test "exposes only the public demo fields" do
      {:ok, user} = Accounts.create_user(@valid_attrs)

      assert Map.keys(Accounts.serialize_user(user)) |> Enum.sort() == [
               :can_organize,
               :email,
               :id,
               :name
             ]
    end
  end
end
