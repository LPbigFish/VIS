defmodule CubeMeetWeb.CompetitionFormLive do
  @moduledoc """
  Saved-draft create/edit for the selected organizer actor (AM4, UC01):
  one ordinary validated form (values kept on failure, DB draft intact),
  real catalog disciplines (each gains exactly one generated final round
  on publish, format from the discipline) and a summary panel. Publish
  first saves the entered draft and then publishes the PERSISTED draft —
  the context re-validates the full configuration; any failure keeps the
  draft and shows the validation errors. Unauthorized actors get a blocked
  panel; only owners of drafts may edit.
  """

  use CubeMeetWeb, :organizer_live_view

  alias CubeMeet.Competitions
  alias CubeMeet.Competitions.Competition
  alias CubeMeetWeb.DemoActor
  alias CubeMeetWeb.Presentation

  @impl true
  def mount(params, session, socket) do
    socket = DemoActor.refresh(socket, params, session)
    {:ok, socket}
  end

  @impl true
  def handle_params(params, url, socket) do
    socket = DemoActor.refresh(socket, params)
    socket = DemoActor.assign_path(socket, url)

    case params do
      %{"id" => id} -> {:noreply, load_competition(socket, id)}
      _ -> {:noreply, guarded_new(socket)}
    end
    |> then(fn {:noreply, socket} -> {:noreply, assign(socket, :current_params, params)} end)
  end

  @impl true
  def handle_event("set-actor", %{"actor_id" => actor_id}, socket) do
    {:noreply, DemoActor.switch(socket, current_params(socket), actor_id)}
  end

  def handle_event("validate", %{"competition" => form}, socket) do
    {:noreply, apply_form(socket, form)}
  end

  def handle_event("save-draft", %{"competition" => form}, socket) do
    save_draft(socket, form)
  end

  # Publish what you see: save the entered draft first, then publish the
  # persisted draft (the context re-validates the full configuration and
  # creates the final rounds; failures leave the draft unchanged). No fake
  # UI readiness gate — the domain rules decide.
  def handle_event("publish", _params, socket) do
    actor = socket.assigns.current_actor
    competition = socket.assigns.competition

    cond do
      is_nil(actor) ->
        {:noreply, put_flash(socket, :error, "Vyberte herce organizátora.")}

      is_nil(competition) ->
        {:noreply, put_flash(socket, :error, "Koncept nenalezen.")}

      true ->
        with {:ok, saved} <- save(socket.assigns.form_source, actor, competition),
             {:ok, published} <- Competitions.publish_competition(actor.id, saved.id) do
          {:noreply,
           socket
           |> put_flash(:info, "Soutěž byla zveřejněna — finální kola byla vygenerována.")
           |> push_navigate(to: ~p"/organizace/#{published.id}/sprava?actor_id=#{actor.id}")}
        else
          {:error, reason} -> publish_failed(socket, reason)
        end
    end
  end

  defp guarded_new(socket) do
    actor = socket.assigns.current_actor

    cond do
      is_nil(actor) ->
        blocked(socket, :visitor)

      not actor.can_organize ->
        blocked(socket, :not_organizer)

      true ->
        assign_new_form(socket, %Competition{}, [])
    end
  end

  defp load_competition(socket, id) do
    actor = socket.assigns.current_actor

    cond do
      is_nil(actor) ->
        blocked(socket, :visitor)

      not actor.can_organize ->
        blocked(socket, :not_organizer)

      true ->
        case Competitions.get_own_competition(actor.id, parse_id(id)) do
          {:ok, %{competition: competition, disciplines: bindings}} ->
            if competition.status == :draft do
              selected = Enum.map(bindings, & &1.discipline_id)

              socket
              |> assign_new_form(competition, selected)
              |> assign(:competition, competition)
            else
              blocked(socket, :not_draft, competition)
            end

          {:error, _} ->
            blocked(socket, :not_found)
        end
    end
  end

  defp blocked(socket, reason, competition \\ nil) do
    socket
    |> assign(:state, :blocked)
    |> assign(:blocked_reason, reason)
    |> assign(:competition, competition)
    |> assign(:console_section, "form")
    |> assign(:page_title, "Nová soutěž")
  end

  defp assign_new_form(socket, competition, selected_discipline_ids) do
    form_source = %{
      "name" => or_empty(competition.name),
      "location" => or_empty(competition.location),
      "capacity" =>
        if(competition.capacity, do: Integer.to_string(competition.capacity), else: ""),
      "starts_at" => to_input(competition.starts_at),
      "ends_at" => to_input(competition.ends_at),
      "registration_deadline" => to_input(competition.registration_deadline)
    }

    changeset = Competition.draft_changeset(competition, %{})

    socket
    |> assign(:state, :ready)
    |> assign(:form_source, form_source)
    |> assign(:form, to_form(changeset))
    |> assign(:selected_disciplines, selected_discipline_ids)
    |> assign(:competition, competition)
    |> assign(:console_section, "form")
    |> assign(:page_title, if(competition.id, do: "Upravit koncept", else: "Nová soutěž"))
    |> assign(:disciplines, fetch_disciplines())
  end

  defp fetch_disciplines do
    {:ok, disciplines} = Competitions.list_catalog_disciplines()
    disciplines
  end

  defp apply_form(socket, form) do
    changeset =
      socket.assigns.competition
      |> Competition.draft_changeset(parse_attrs(form))
      |> Map.put(:action, :validate)

    socket
    |> assign(:form_source, form)
    |> assign(:form, to_form(changeset))
    |> assign(:selected_disciplines, selected_ids(form["discipline_ids"]))
  end

  defp save_draft(socket, form) do
    actor = socket.assigns.current_actor

    cond do
      is_nil(actor) ->
        {:noreply, put_flash(socket, :error, "Vyberte herce organizátora.")}

      not actor.can_organize ->
        {:noreply, put_flash(socket, :error, "Tento herec není organizátor.")}

      true ->
        case save(form, actor, socket.assigns.competition) do
          {:ok, saved} ->
            {:noreply,
             socket
             |> put_flash(:info, "Koncept byl uložen.")
             |> push_navigate(to: ~p"/organizace/#{saved.id}/uprava?actor_id=#{actor.id}")}

          {:error, reason} ->
            {:noreply, save_failed(socket, form, reason)}
        end
    end
  end

  defp save(form, actor, competition) do
    attrs = parse_attrs(form)

    if competition && competition.id do
      Competitions.update_draft(actor.id, competition.id, attrs)
    else
      Competitions.create_competition(actor.id, attrs)
    end
  end

  defp save_failed(socket, form, %Ecto.Changeset{} = changeset) do
    changeset = Map.put(changeset, :action, :save)

    socket
    |> assign(:form_source, form)
    |> assign(:form, to_form(changeset))
    |> assign(:selected_disciplines, selected_ids(form["discipline_ids"]))
    |> put_flash(:error, "Koncept se neuložil — zkontrolujte zadané údaje.")
  end

  defp save_failed(socket, _form, reason) do
    socket
    |> put_flash(:error, Presentation.error_message(reason))
  end

  defp publish_failed(socket, %Ecto.Changeset{} = changeset) do
    message =
      changeset.errors
      |> Enum.map(fn {field, {text, _}} -> "#{field}: #{text}" end)
      |> Enum.join("; ")

    {:noreply,
     socket
     |> put_flash(:error, "Zveřejnění se nepodařilo — koncept zůstal nezměněn. #{message}")}
  end

  defp publish_failed(socket, reason) do
    {:noreply,
     socket
     |> put_flash(:error, Presentation.error_message(reason))}
  end

  defp selected_ids(nil), do: []

  defp selected_ids(ids) when is_list(ids) do
    Enum.flat_map(ids, fn raw ->
      case Integer.parse(raw) do
        {id, ""} when id > 0 -> [id]
        _ -> []
      end
    end)
  end

  defp selected_ids(id) when is_binary(id), do: selected_ids([id])
  defp selected_ids(_), do: []

  defp parse_attrs(form) do
    %{
      name: present_or_nil(form["name"]),
      location: present_or_nil(form["location"]),
      capacity: parse_int(form["capacity"]),
      starts_at: parse_datetime(form["starts_at"]),
      ends_at: parse_datetime(form["ends_at"]),
      registration_deadline: parse_datetime(form["registration_deadline"]),
      discipline_ids: parse_discipline_ids(form["discipline_ids"])
    }
  end

  defp parse_discipline_ids(nil), do: nil
  defp parse_discipline_ids(ids), do: selected_ids(ids)

  defp present_or_nil(nil), do: nil
  defp present_or_nil(""), do: nil
  defp present_or_nil(value), do: value

  defp parse_int(nil), do: nil
  defp parse_int(""), do: nil

  defp parse_int(raw) do
    case Integer.parse(raw) do
      {int, ""} -> int
      # uncarsable values keep the changeset's "is invalid" field error
      _ -> :invalid
    end
  end

  defp parse_datetime(nil), do: nil
  defp parse_datetime(""), do: nil

  # datetime-local inputs omit seconds ("YYYY-MM-DDTHH:MM")
  defp parse_datetime(raw) when is_binary(raw) do
    raw =
      if Regex.match?(~r/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/, raw), do: raw <> ":00", else: raw

    case NaiveDateTime.from_iso8601(raw) do
      {:ok, naive} ->
        {:ok, dt} = DateTime.from_naive(naive, "Etc/UTC")
        dt

      {:error, _} ->
        :invalid
    end
  end

  defp parse_datetime(_other), do: nil

  defp or_empty(nil), do: ""
  defp or_empty(value), do: value

  defp to_input(nil), do: ""
  defp to_input(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%dT%H:%M")

  defp parse_id(raw) do
    case Integer.parse(raw) do
      {id, ""} when id > 0 -> id
      _ -> 0
    end
  end

  defp current_params(socket), do: Map.get(socket.assigns, :current_params) || %{}

  defp field_class(form, field) do
    if Keyword.has_key?(form.source.errors, field), do: "invalid", else: ""
  end

  # Generated-round summary per catalog scoring method (Mo3 ≠ Bo3).
  defp round_summary(:average_of_five), do: "1 kolo · 5 pokusů (Ao5)"
  defp round_summary(:best_of_three), do: "1 kolo · 3 pokusy (Bo3)"
  defp round_summary(:mean_of_three), do: "1 kolo · 3 pokusy (Mo3)"
  defp round_summary(_method), do: "1 kolo"
end
