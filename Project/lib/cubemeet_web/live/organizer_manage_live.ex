defmodule CubeMeetWeb.OrganizerManageLive do
  @moduledoc """
  Owner console for one competition (AM4, UC03/UC05/UC07/UC08)
  """

  use CubeMeetWeb, :organizer_live_view

  alias CubeMeet.Accounts
  alias CubeMeet.Competitions
  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Registrations
  alias CubeMeet.Results
  alias CubeMeetWeb.DemoActor
  alias CubeMeetWeb.Presentation

  @impl true
  def mount(%{"id" => id} = params, session, socket) do
    socket = DemoActor.refresh(socket, params, session)

    case owned(socket, id) do
      {:ok, competition} ->
        if connected?(socket) do
          Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.competition_topic(competition.id))
        end

      _ ->
        :ok
    end

    {:ok, socket}
  end

  @impl true
  def handle_params(params, url, socket) do
    socket = DemoActor.assign_path(socket, url)
    {:noreply, load(socket, params)}
  end

  @impl true
  def handle_event("set-actor", %{"actor_id" => actor_id}, socket) do
    {:noreply, DemoActor.switch(socket, current_params(socket), actor_id)}
  end

  def handle_event("approve", %{"id" => id}, socket) do
    with_actor(socket, fn socket, actor ->
      case Registrations.approve_registration(actor.id, parse_id(id)) do
        {:ok, %{status: :approved}} ->
          {:noreply, socket |> put_flash(:info, "Přihláška byla schválena.") |> reload()}

        {:ok, %{status: :rejected, rejection_reason: reason}} ->
          {:noreply,
           socket
           |> put_flash(:error, "Kapacita je naplněná — přihláška byla zamítnuta: #{reason}")
           |> reload()}

        {:error, reason} ->
          {:noreply, socket |> put_flash(:error, Presentation.error_message(reason)) |> reload()}
      end
    end)
  end

  def handle_event("begin-reject", %{"id" => id}, socket) do
    {:noreply, assign(socket, :rejecting_registration, parse_id(id))}
  end

  def handle_event("cancel-reject", _params, socket) do
    {:noreply, assign(socket, :rejecting_registration, nil)}
  end

  def handle_event("confirm-reject", %{"registration_id" => id, "reason" => reason}, socket) do
    with_actor(socket, fn socket, actor ->
      case Registrations.reject_registration(actor.id, parse_id(id), reason) do
        {:ok, _} ->
          {:noreply,
           socket
           |> assign(:rejecting_registration, nil)
           |> put_flash(:info, "Přihláška byla zamítnuta.")
           |> reload()}

        {:error, %Ecto.Changeset{errors: [rejection_reason: {"can't be blank", _}]}} ->
          {:noreply, put_flash(socket, :error, "Důvod zamítnutí je povinný.")}

        {:error, reason} ->
          {:noreply, socket |> put_flash(:error, Presentation.error_message(reason)) |> reload()}
      end
    end)
  end

  def handle_event("assign-recorder", %{"round_id" => round_id, "user_id" => user_id}, socket) do
    with_actor(socket, fn socket, actor ->
      case Competitions.assign_recorder(actor.id, parse_id(round_id), parse_id(user_id)) do
        {:ok, _} ->
          {:noreply, socket |> put_flash(:info, "Zapisovatel byl přidělen.") |> reload()}

        {:error, reason} ->
          {:noreply,
           socket
           |> put_flash(:error, Presentation.error_message(reason))
           |> reload()}
      end
    end)
  end

  def handle_event("revoke-recorder", %{"round_id" => round_id, "user_id" => user_id}, socket) do
    with_actor(socket, fn socket, actor ->
      case Competitions.revoke_recorder(actor.id, parse_id(round_id), parse_id(user_id)) do
        {:ok, _} ->
          {:noreply, socket |> put_flash(:info, "Zapisovatel byl odvolán.") |> reload()}

        {:error, reason} ->
          {:noreply, socket |> put_flash(:error, Presentation.error_message(reason)) |> reload()}
      end
    end)
  end

  def handle_event("round-action", %{"action" => "start", "round_id" => round_id}, socket) do
    run_round_action(socket, :start_round, round_id, "Kolo bylo zahájeno — soutěž nyní probíhá.")
  end

  def handle_event("round-action", %{"action" => "close", "round_id" => round_id}, socket) do
    run_round_action(socket, :close_round, round_id, "Kolo bylo uzavřeno.")
  end

  def handle_event("round-action", %{"action" => "reopen", "round_id" => round_id}, socket) do
    run_round_action(socket, :reopen_round, round_id, "Kolo bylo znovu otevřeno.")
  end

  def handle_event("export-results", _params, socket) do
    with_actor(socket, fn socket, actor ->
      case Map.get(socket.assigns, :competition) do
        nil ->
          {:noreply, put_flash(socket, :error, "Správa není dostupná.")}

        competition ->
          case Results.export_final_results(actor.id, competition.id) do
            {:ok, export} ->
              {:noreply,
               socket
               |> put_flash(:info, "Export byl uložen jako #{export.filename}.")
               |> reload()}

            {:error, {:storage, reason}} ->
              {:noreply,
               put_flash(
                 socket,
                 :error,
                 "Uložení exportu selhalo (#{inspect(reason)}) — zkuste export zopakovat."
               )}

            {:error, reason} ->
              {:noreply, put_flash(socket, :error, Presentation.error_message(reason))}
          end
      end
    end)
  end

  def handle_event("begin-publish", _params, socket) do
    {:noreply, assign(socket, :confirm_publish, true)}
  end

  def handle_event("cancel-publish", _params, socket) do
    {:noreply, assign(socket, :confirm_publish, false)}
  end

  def handle_event("confirm-publish", _params, socket) do
    with_actor(socket, fn socket, actor ->
      preview = socket.assigns.publication
      competition = socket.assigns.competition

      cond do
        is_nil(preview) ->
          {:noreply, socket |> assign(:confirm_publish, false) |> reload()}

        true ->
          case Results.confirm_publication(actor.id, competition.id, preview.data_version) do
            {:ok, _competition} ->
              {:noreply,
               socket
               |> assign(:confirm_publish, false)
               |> put_flash(:info, "Výsledky byly zveřejněny — soutěž je uzavřená.")
               |> reload()}

            {:error, :stale_version} ->
              {:noreply,
               socket
               |> assign(:confirm_publish, false)
               |> put_flash(:error, Presentation.error_message(:stale_version))
               |> reload()}

            {:error, :round_incomplete} ->
              {:noreply,
               socket
               |> assign(:confirm_publish, false)
               |> put_flash(:error, "Zveřejnění zamítnuto — soutěž nemá kompletní výsledky.")
               |> reload()}

            {:error, reason} ->
              {:noreply,
               socket
               |> assign(:confirm_publish, false)
               |> put_flash(:error, Presentation.error_message(reason))
               |> reload()}
          end
      end
    end)
  end

  @impl true
  def handle_info({_event, _payload}, socket) do
    # Post-commit events refresh the data silently; action feedback in flash
    # must not be overwritten by the actor's own broadcast echo.
    {:noreply, reload(socket)}
  end

  defp load(socket, params) do
    socket = DemoActor.refresh(socket, params)

    case owned(socket, params["id"]) do
      {:ok, competition} ->
        {:ok, registrations} =
          Competitions.list_competition_registrations_with_details(
            actor_id(socket),
            competition.id
          )

        rounds = Competitions.list_rounds(competition.id)
        users = Accounts.list_users()
        publication = publication_preview(socket.assigns.current_actor, competition)

        socket
        |> assign(:state, :ready)
        |> assign(:competition, competition)
        |> assign(:registrations, registrations)
        |> assign(:rounds, elem(rounds, 1))
        |> assign(:recorders, load_recorders(elem(rounds, 1)))
        |> assign(:users, users)
        |> assign(:publication, publication)
        |> assign(:preview_rounds, preview_rounds(elem(rounds, 1), publication))
        |> assign(:export, existing_export(competition))
        |> assign(:rejecting_registration, nil)
        |> assign(:confirm_publish, false)
        |> assign(:console_section, "dashboard")
        |> assign(:page_title, "Správa: #{competition.name}")
        |> assign(:current_params, params)

      {:error, _} ->
        socket
        |> assign(:state, :blocked)
        |> assign(:console_section, "dashboard")
        |> assign(:page_title, "Správa soutěže")
        |> assign(:current_params, params)
    end
  end

  defp reload(socket), do: load(socket, current_params(socket))

  defp publication_preview(actor, competition) do
    case Results.prepare_publication(actor.id, competition.id) do
      {:ok, preview} -> preview
      {:error, _} -> nil
    end
  end

  defp preview_rounds(_rounds, nil), do: []

  defp preview_rounds(rounds, publication) do
    info = Map.new(rounds, &{&1.id, &1})

    Enum.map(publication.results, fn preview_round ->
      round = info[preview_round.round_id]
      names = names_for_round(preview_round.round_id)

      %{
        label: label(round),
        entries:
          Enum.map(preview_round.entries, fn entry ->
            Map.put(entry, :user_name, names[entry.round_result_id] || "—")
          end)
      }
    end)
  end

  defp label(nil), do: "—"
  defp label(round), do: "#{round.discipline_name} — #{round.number}. kolo"

  defp names_for_round(round_id) do
    case Results.round_results(round_id) do
      {:ok, %{results: rows}} -> Map.new(rows, &{&1.round_result_id, &1.user_name})
      {:error, _} -> %{}
    end
  end

  # Existing saved export for download links — read-only; never generates one.
  defp existing_export(%{status: :closed} = competition) do
    case Results.saved_export(competition.id) do
      {:ok, export} -> export
      {:error, _} -> nil
    end
  end

  defp existing_export(_competition), do: nil

  defp load_recorders(rounds) do
    Map.new(rounds, fn round ->
      {:ok, recorders} = Competitions.list_round_recorders(round.id)
      {round.id, recorders}
    end)
  end

  defp run_round_action(socket, action, round_id, success_message) do
    with_actor(socket, fn socket, actor ->
      case apply(Competitions, action, [actor.id, parse_id(round_id)]) do
        {:ok, _round} ->
          {:noreply, socket |> put_flash(:info, success_message) |> reload()}

        {:error, reason} ->
          {:noreply, socket |> put_flash(:error, Presentation.error_message(reason)) |> reload()}
      end
    end)
  end

  # Forged-event guard (AM3): mutations require a selected actor; ownership
  # and capabilities are then re-checked by the contexts on every call.
  defp with_actor(socket, fun) do
    case socket.assigns.current_actor do
      nil -> {:noreply, put_flash(socket, :error, "Vyberte herece.")}
      actor -> fun.(socket, actor)
    end
  end

  defp owned(socket, raw_id) do
    actor = socket.assigns.current_actor

    cond do
      is_nil(actor) ->
        {:error, :visitor}

      not actor.can_organize ->
        {:error, :not_organizer}

      true ->
        case Competitions.get_own_competition(actor.id, parse_id(raw_id)) do
          {:ok, %{competition: competition}} -> {:ok, competition}
          {:error, _} = error -> error
        end
    end
  end

  defp actor_id(socket), do: socket.assigns.current_actor.id

  defp recorder?(nil, _user_id), do: false
  defp recorder?(recorders, user_id), do: Enum.any?(recorders, &(&1.user_id == user_id))

  defp round_ids_text(ids), do: Enum.map_join(ids, ", ", &Integer.to_string/1)

  defp format_pill(:average_of_five), do: "Ao5"
  defp format_pill(:best_of_three), do: "Bo3"
  defp format_pill(:mean_of_three), do: "Mo3"
  defp format_pill(_format), do: "Kolo"

  defp preview_class(preview) do
    if preview.ready_to_publish, do: "preview-item preview-ok", else: "preview-item"
  end

  defp parse_id(raw) when is_binary(raw) do
    case Integer.parse(raw) do
      {id, ""} when id > 0 -> id
      _ -> 0
    end
  end

  defp parse_id(id) when is_integer(id), do: id
  defp parse_id(_other), do: 0

  defp current_params(socket), do: Map.get(socket.assigns, :current_params) || %{}
end
