defmodule CubeMeet.DemoSeed do
  @moduledoc """
  Reproducible non-production demo seed
  """

  import Ecto.Query

  alias CubeMeet.{Accounts, Competitions, Registrations, Results}
  alias CubeMeet.Competitions.{Competition, Discipline}
  alias CubeMeet.Repo

  @catalog [
    %{name: "3×3×3 Cube", puzzle_type: "3x3x3", scoring_method: :average_of_five},
    %{name: "2×2×2 Cube", puzzle_type: "2x2x2", scoring_method: :average_of_five},
    %{name: "4×4×4 Cube", puzzle_type: "4x4x4", scoring_method: :average_of_five},
    %{name: "Pyraminx", puzzle_type: "pyraminx", scoring_method: :average_of_five},
    %{name: "3×3×3 One-Handed", puzzle_type: "3x3x3-oh", scoring_method: :average_of_five},
    %{name: "6×6×6 Cube", puzzle_type: "6x6x6", scoring_method: :mean_of_three}
  ]

  @demo_users [
    %{name: "Demo Organizátor", email: "organizator@demo.cubemeet.cz", can_organize: true},
    %{name: "Demo Zapisovatel", email: "zapisovatel@demo.cubemeet.cz", can_organize: false},
    %{name: "Demo Soutěžící 1", email: "souteznik1@demo.cubemeet.cz", can_organize: false},
    %{name: "Demo Soutěžící 2", email: "souteznik2@demo.cubemeet.cz", can_organize: false},
    %{name: "Demo Soutěžící 3", email: "souteznik3@demo.cubemeet.cz", can_organize: false},
    %{name: "Demo Soutěžící 4", email: "souteznik4@demo.cubemeet.cz", can_organize: false},
    %{name: "Demo Nepověřený", email: "nepovereny@demo.cubemeet.cz", can_organize: false}
  ]

  @closed_name "Demo uzavřená soutěž (seed)"

  @doc """
  Refuses production environments
  """
  def guard!(env \\ Mix.env()) do
    if env == :prod do
      raise("Demo seed refuses production environments (non-production demo tooling)")
    end

    :ok
  end

  @doc "Seeds catalog, demo identities and the four competition states."
  def seed do
    guard!()
    disciplines = seed_catalog()
    users = seed_users()

    %{
      disciplines: disciplines,
      users: users,
      closed: seed_closed(users, disciplines),
      fresh: seed_fresh_states(users, disciplines)
    }
  end

  defp seed_catalog do
    Enum.map(@catalog, fn attrs ->
      Repo.one(
        from(d in Discipline, where: d.name == ^attrs.name, select: %{id: d.id, name: d.name})
      ) ||
        (fn ->
           {:ok, inserted} = %Discipline{} |> Discipline.changeset(attrs) |> Repo.insert()
           %{id: inserted.id, name: inserted.name}
         end).()
    end)
  end

  defp seed_users do
    Enum.map(@demo_users, fn attrs ->
      Repo.one(from(u in Accounts.User, where: u.email == ^attrs.email)) ||
        case Accounts.create_user(attrs) do
          {:ok, user} -> user
          {:error, changeset} -> raise("demo seed user failed: #{inspect(changeset.errors)}")
        end
    end)
    |> Enum.map(&%{id: &1.id, name: &1.name, email: &1.email, can_organize: &1.can_organize})
  end

  defp seed_closed(users, disciplines) do
    organizer = Enum.find(users, &(&1.email == "organizator@demo.cubemeet.cz"))
    recorder = Enum.find(users, &(&1.email == "zapisovatel@demo.cubemeet.cz"))

    if Repo.one(from(c in Competition, where: c.name == ^@closed_name, select: c.id)) do
      %{status: :already_seeded, name: @closed_name}
    else
      contestants = users |> Enum.filter(&String.contains?(&1.email, "souteznik")) |> Enum.take(3)

      {:ok, competition} =
        create(organizer.id, "Demo uzavřená soutěž (seed)", [hd(disciplines)], 3)

      {:ok, _} = Competitions.publish_competition(organizer.id, competition.id)
      round = only_round(competition.id)
      [binding_id] = offered_binding_ids(competition.id)

      registrations =
        Enum.map(contestants, fn contestant ->
          {:ok, _} =
            Registrations.submit_registration(contestant.id, competition.id, [binding_id])

          registration =
            Repo.one!(
              from(r in CubeMeet.Registrations.Registration,
                where: r.competition_id == ^competition.id and r.user_id == ^contestant.id
              )
            )

          {:ok, _} = Registrations.approve_registration(organizer.id, registration.id)
          registration.id
        end)

      {:ok, _} = Competitions.assign_recorder(organizer.id, round.id, recorder.id)
      {:ok, _} = Competitions.start_round(organizer.id, round.id)

      record_all(registrations, recorder.id, round.id)

      {:ok, _} = Competitions.close_round(organizer.id, round.id)

      {:ok, closed} =
        Results.confirm_publication(organizer.id, competition.id, fresh_version(competition.id))

      %{status: closed.status, name: closed.name, id: closed.id}
    end
  end

  defp seed_fresh_states(users, disciplines) do
    organizer = Enum.find(users, &(&1.email == "organizator@demo.cubemeet.cz"))
    recorder = Enum.find(users, &(&1.email == "zapisovatel@demo.cubemeet.cz"))
    contestant = Enum.find(users, &(&1.email == "souteznik1@demo.cubemeet.cz"))

    suffix =
      Calendar.strftime(DateTime.utc_now(), "%Y-%m-%d %H:%M:%S") <>
        "-#{System.unique_integer([:positive])}"

    {:ok, draft} = create(organizer.id, "Demo koncept (#{suffix})", disciplines, 16)

    {:ok, open} =
      create(organizer.id, "Demo otevřená soutěž (#{suffix})", Enum.take(disciplines, 2), 16)

    {:ok, _} = Competitions.publish_competition(organizer.id, open.id)

    {:ok, running} =
      create(organizer.id, "Demo probíhající soutěž (#{suffix})", Enum.take(disciplines, 1), 4)

    {:ok, _} = Competitions.publish_competition(organizer.id, running.id)
    round = only_round(running.id)

    [binding_id] = offered_binding_ids(running.id)

    {:ok, registration} =
      Registrations.submit_registration(contestant.id, running.id, [binding_id])

    {:ok, _} = Registrations.approve_registration(organizer.id, registration.id)
    {:ok, _} = Competitions.assign_recorder(organizer.id, round.id, recorder.id)
    {:ok, _} = Competitions.start_round(organizer.id, round.id)

    result = round_result_for(round.id, contestant.id)

    Enum.each(1..3, fn n ->
      {:ok, _} =
        Results.record_attempt(recorder.id, result.id, %{
          attempt_number: n,
          time_cs: 600 + n * 10,
          status: :ok
        })
    end)

    %{
      draft: %{id: draft.id, status: draft.status},
      open: %{id: open.id, status: "published"},
      running: %{
        id: running.id,
        round_id: round.id,
        round_result_id: result.id,
        status: "running"
      }
    }
  end

  defp create(organizer_id, name, disciplines, capacity) do
    now = DateTime.utc_now(:second)

    Competitions.create_competition(organizer_id, %{
      name: name,
      location: "Demo Brno",
      capacity: capacity,
      starts_at: DateTime.add(now, 31 * 24 * 3600, :second),
      ends_at: DateTime.add(now, 33 * 24 * 3600, :second),
      registration_deadline: DateTime.add(now, 30 * 24 * 3600, :second),
      discipline_ids: Enum.map(disciplines, & &1.id)
    })
  end

  defp offered_binding_ids(competition_id) do
    from(cd in CubeMeet.Competitions.CompetitionDiscipline,
      where: cd.competition_id == ^competition_id,
      order_by: [asc: cd.id],
      select: cd.id
    )
    |> Repo.all()
  end

  defp only_round(competition_id) do
    Repo.one!(from(r in CubeMeet.Competitions.Round, where: r.competition_id == ^competition_id))
  end

  defp round_result_for(round_id, user_id) do
    Repo.one!(
      from(rr in CubeMeet.Results.RoundResult,
        join: p in CubeMeet.Registrations.DisciplineParticipation,
        on: p.id == rr.discipline_participation_id,
        join: reg in CubeMeet.Registrations.Registration,
        on: reg.id == p.registration_id,
        where: rr.round_id == ^round_id and reg.user_id == ^user_id
      )
    )
  end

  defp record_all(registration_ids, recorder, round_id) do
    Enum.each(registration_ids, fn registration_id ->
      registration = Repo.get!(CubeMeet.Registrations.Registration, registration_id)
      result = round_result_for(round_id, registration.user_id)

      Enum.each(1..5, fn n ->
        {:ok, _} =
          Results.record_attempt(recorder, result.id, %{
            attempt_number: n,
            time_cs: 700 + registration_id * 5 + n * 7,
            status: :ok
          })
      end)
    end)
  end

  defp fresh_version(competition_id) do
    Repo.one!(from(c in Competition, where: c.id == ^competition_id, select: c.data_version))
  end
end
