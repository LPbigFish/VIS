defmodule CubeMeetWeb.RecorderLive do
  @moduledoc """
  Responsive recorder console (AM4/T9, UC04/UC09/UC10): ONE attempt table
  for every screen size (horizontal scroll on small screens) and ONE editor
  form with a simple new-attempt/correct-attempt mode — shared time input
  (native decimal keyboard, `Presentation.parse_time_cs/1`), OK/+2/DNF/DNS
  modifiers, mandatory correction reason with the real authorized before/
  after audit, and value preservation across validation errors and PubSub
  reloads.

  Every write goes through the existing `Results` context, which re-checks
  the stored assignment/round/competition state per event — the UI grants
  nothing and hidden fields cannot retarget a write (the server re-checks
  the target against the loaded round). Duplicate writes never overwrite
  (`:attempt_exists` surfaces the saved value and the correction route).
  Round/competition PubSub topics refresh attempts/ranks live.
  """

  use CubeMeetWeb, :live_view

  alias CubeMeet.Competitions
  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Results
  alias CubeMeetWeb.DemoActor
  alias CubeMeetWeb.Presentation

  @modifier_keys ~w(ok penalty dnf dns)

  @impl true
  def mount(params, session, socket) do
    {:ok, socket |> DemoActor.refresh(params, session) |> assign(:subscribed, nil)}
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

  def handle_event("select-round", %{"round_id" => round_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/zapis?round=#{parse_id(round_id)}")}
  end

  def handle_event("select-participant", %{"round_result_id" => id}, socket) do
    case participant(socket, parse_id(id)) do
      %{next_missing: n} = p when is_integer(n) ->
        {:noreply, assign(socket, :editor, new_editor(p, n))}

      _other ->
        {:noreply, put_flash(socket, :info, "Tento soutěžící má už všechny pokusy zapsané.")}
    end
  end

  def handle_event("begin-correct", %{"attempt_id" => raw_id}, socket) do
    with_actor(socket, fn socket, actor ->
      attempt_id = parse_id(raw_id)

      case Results.attempt_history(actor.id, attempt_id) do
        {:ok, %{attempt: attempt, changes: changes}} ->
          participant = participant(socket, attempt.round_result_id)

          if participant && attempt_in?(participant, attempt_id) do
            {:noreply, assign(socket, :editor, correction_editor(participant, attempt, changes))}
          else
            {:noreply, put_flash(socket, :error, Presentation.error_message(:not_found))}
          end

        {:error, reason} when is_atom(reason) ->
          {:noreply, put_flash(socket, :error, Presentation.error_message(reason))}

        {:error, _other} ->
          {:noreply, put_flash(socket, :error, Presentation.error_message(:forbidden))}
      end
    end)
  end

  # Typed values stay in the assign, so validation errors and PubSub reloads
  # never lose time, modifier or reason while the editor is open.
  def handle_event("form-change", params, socket) do
    {:noreply,
     update_editor(socket, fn editor ->
       editor
       |> maybe_put(:time, params["time"])
       |> maybe_put(:reason, params["reason"])
     end)}
  end

  def handle_event("set-modifier", %{"modifier" => modifier}, socket)
      when modifier in @modifier_keys do
    # Values outside @modifier_keys fall through to the ignore clause, so a
    # forged toggle cannot change the saved status.
    {:noreply, update_editor(socket, fn editor -> %{editor | modifier: modifier} end)}
  end

  def handle_event("set-modifier", _params, socket), do: {:noreply, socket}

  def handle_event("cancel-editor", _params, socket) do
    {:noreply, assign(socket, :editor, nil)}
  end

  def handle_event("save-attempt", params, socket) do
    with_actor(socket, fn socket, actor ->
      case socket.assigns.editor do
        nil ->
          {:noreply, socket}

        editor ->
          editor = %{editor | time: params["time"] || editor.time}

          round_result_id = parse_id(params["round_result_id"])

          if editor.round_result_id != round_result_id or not loaded?(socket, round_result_id) do
            {:noreply, put_flash(socket, :error, "Neplatný cílový pokus.")}
          else
            save_editor(socket, actor, editor, params)
          end
      end
    end)
  end

  @impl true
  def handle_info({_event, _payload}, socket) do
    # Post-commit events refresh data silently; the open editor keeps its
    # values (the context re-validates on save) — no stale private reset
    # beyond actor/round switches, which run through load/2.
    {:noreply, reload(socket)}
  end

  defp new_editor(participant, attempt_number) do
    %{
      mode: :new,
      round_result_id: participant.round_result_id,
      user_name: participant.user_name,
      attempt_number: attempt_number,
      attempt_id: nil,
      original: nil,
      time: "",
      modifier: "ok",
      reason: nil,
      error: nil,
      history: nil
    }
  end

  defp correction_editor(participant, attempt, changes) do
    %{
      mode: :correct,
      round_result_id: attempt.round_result_id,
      user_name: participant.user_name,
      attempt_number: attempt.attempt_number,
      attempt_id: attempt.id,
      original: original_text(attempt),
      time: if(attempt.time_cs, do: Presentation.format_time_cs(attempt.time_cs), else: ""),
      modifier: modifier_of(attempt),
      reason: "",
      error: nil,
      history: changes
    }
  end

  defp save_editor(socket, actor, %{mode: :correct} = editor, params) do
    editor = %{editor | reason: params["reason"] || editor.reason}

    cond do
      String.trim(editor.reason) == "" ->
        {:noreply,
         assign(socket,
           editor: %{
             editor
             | error: "Důvod opravy je povinný — oprava se nezapsala."
           }
         )}

      editor.attempt_id != parse_id(params["attempt_id"]) ->
        {:noreply, put_flash(socket, :error, "Neplatný cílový pokus.")}

      true ->
        do_correct(socket, actor, editor)
    end
  end

  defp save_editor(socket, actor, %{mode: :new} = editor, _params) do
    do_save(socket, actor, editor)
  end

  defp do_save(socket, actor, editor) do
    case attempt_attrs(editor) do
      :error ->
        {:noreply, assign(socket, :editor, %{editor | error: time_error(editor.modifier)})}

      {:ok, attrs} ->
        attrs = Map.put(attrs, :attempt_number, editor.attempt_number)

        case Results.record_attempt(actor.id, editor.round_result_id, attrs) do
          {:ok, _} ->
            socket
            |> reload()
            |> reopen_next(editor.round_result_id, "Pokus #{editor.attempt_number} byl zapsán.")

          {:error, :attempt_exists} ->
            {:noreply,
             socket
             |> reload()
             |> assign(
               :editor,
               %{
                 editor
                 | error:
                     "Pokus už je zapsaný — zápis nepřepsal uloženou hodnotu, použijte opravu."
               }
             )}

          {:error, %Ecto.Changeset{} = changeset} ->
            {:noreply, assign(socket, :editor, %{editor | error: changeset_message(changeset)})}

          {:error, reason} when is_atom(reason) ->
            {:noreply,
             socket
             |> reload()
             |> assign(:editor, %{editor | error: Presentation.error_message(reason)})}
        end
    end
  end

  defp reopen_next(socket, round_result_id, message) do
    case participant(socket, round_result_id) do
      %{next_missing: n} = p when is_integer(n) ->
        {:noreply,
         socket
         |> put_flash(:info, message)
         |> assign(:editor, new_editor(p, n))}

      %{user_name: user_name} ->
        {:noreply, put_flash(socket, :info, message <> " #{user_name} má výsledek kompletní.")}

      _ ->
        {:noreply, put_flash(socket, :info, message)}
    end
  end

  defp do_correct(socket, actor, editor) do
    case attempt_attrs(editor) do
      :error ->
        {:noreply, assign(socket, :editor, %{editor | error: time_error(editor.modifier)})}

      {:ok, attrs} ->
        case Results.correct_attempt(actor.id, editor.attempt_id, attrs, editor.reason) do
          {:ok, _} ->
            # keep the editor open with the fresh authorized audit (incl.
            # this correction); the local editor was never assigned before reload
            history =
              case Results.attempt_history(actor.id, editor.attempt_id) do
                {:ok, %{changes: changes}} -> changes
                {:error, _} -> editor.history
              end

            {:noreply,
             socket
             |> reload()
             |> assign(:editor, %{editor | history: history, error: nil})
             |> put_flash(:info, "Pokus #{editor.attempt_number} byl opraven.")}

          {:error, :invalid_reason} ->
            {:noreply, assign(socket, :editor, %{editor | error: "Důvod opravy je povinný."})}

          {:error, %Ecto.Changeset{} = changeset} ->
            {:noreply, assign(socket, :editor, %{editor | error: changeset_message(changeset)})}

          {:error, reason} when is_atom(reason) ->
            {:noreply,
             socket
             |> reload()
             |> assign(:editor, %{editor | error: Presentation.error_message(reason)})}
        end
    end
  end

  # Modifier toggle → stored attempt fields (no duplicate scoring paths):
  # OK = valid time, +2 = valid time with 2s penalty, DNF keeps an optional
  # measured time (ignored by scoring), DNS never stores a time.
  defp attempt_attrs(%{modifier: "dns", time: _time}) do
    {:ok, %{status: :dns, penalty_seconds: 0}}
  end

  defp attempt_attrs(%{modifier: "dnf", time: time}) do
    case blank_or_parse(time) do
      {:ok, nil} -> {:ok, %{status: :dnf, penalty_seconds: 0}}
      {:ok, cs} -> {:ok, %{status: :dnf, time_cs: cs, penalty_seconds: 0}}
      :error -> :error
    end
  end

  defp attempt_attrs(%{modifier: modifier, time: time}) do
    case Presentation.parse_time_cs(time) do
      {:ok, cs} ->
        {:ok,
         %{
           status: :ok,
           time_cs: cs,
           penalty_seconds: if(modifier == "penalty", do: 2, else: 0)
         }}

      :error ->
        :error
    end
  end

  defp blank_or_parse(time) do
    if String.trim(time) == "",
      do: {:ok, nil},
      else: Presentation.parse_time_cs(time)
  end

  defp time_error("dnf"),
    do: "Neplatný čas — zadejte sekundy (6.84) nebo minuty (1:02.34), nebo pole nechte prázdné."

  defp time_error(_modifier), do: "Neplatný čas — zadejte sekundy (6.84) nebo minuty (1:02.34)."

  defp changeset_message(changeset) do
    case List.first(changeset.errors) do
      {_field, {message, _opts}} -> Presentation.translate_error(message)
      _other -> Presentation.error_message(nil)
    end
  end

  defp modifier_of(%{status: :ok, penalty_seconds: 2}), do: "penalty"
  defp modifier_of(%{status: :ok}), do: "ok"
  defp modifier_of(%{status: :dnf}), do: "dnf"
  defp modifier_of(%{status: :dns}), do: "dns"

  defp original_text(%{status: :dns}), do: "DNS"
  defp original_text(%{status: :dnf, time_cs: nil}), do: "DNF"

  defp original_text(%{status: :dnf} = attempt),
    do: "DNF (čas #{Presentation.format_time_cs(attempt.time_cs)} se nezapočítává)"

  defp original_text(%{status: :ok, penalty_seconds: 2} = attempt),
    do: Presentation.format_time_cs(attempt.time_cs) <> " (+2 s)"

  defp original_text(%{status: :ok} = attempt), do: Presentation.format_time_cs(attempt.time_cs)

  defp load(socket, params) do
    socket =
      DemoActor.refresh(socket, params)
      |> assign(:editor, nil)
      |> assign(:current_params, params)

    case socket.assigns.current_actor do
      nil ->
        socket
        |> subscribe_round(nil)
        |> assign(state: :visitor, assigned_rounds: [], round: nil, participants: [])

      actor ->
        case Competitions.list_assigned_rounds(actor.id) do
          {:ok, assigned} ->
            round = selected_round(assigned, params["round"])
            load_round(socket, assigned, round)

          {:error, _} ->
            socket
            |> subscribe_round(nil)
            |> assign(state: :blocked, assigned_rounds: [], round: nil, participants: [])
        end
    end
  end

  defp load_round(socket, assigned, nil) do
    state = if assigned == [], do: :no_rounds, else: :unassigned

    socket
    |> subscribe_round(nil)
    |> assign(state: state, assigned_rounds: assigned, round: nil, participants: [])
  end

  defp load_round(socket, assigned, round) do
    case Results.round_results(round.id) do
      {:ok, snapshot} ->
        participants =
          Enum.map(snapshot.results, fn row ->
            attempts = Map.new(row.attempts, &{&1.attempt_number, &1})
            missing = Enum.reject(1..round.attempt_count, &Map.has_key?(attempts, &1))

            Map.merge(row, %{
              attempts_by: attempts,
              attempt_count: round.attempt_count,
              recorded: round.attempt_count - length(missing),
              next_missing: List.first(missing)
            })
          end)

        socket
        |> assign(
          state: :round,
          assigned_rounds: assigned,
          round: round,
          participants: participants,
          final: snapshot.final,
          round_version: snapshot.version
        )
        |> subscribe_round(round)

      {:error, _} ->
        socket
        |> subscribe_round(nil)
        |> assign(
          state: :blocked,
          assigned_rounds: assigned,
          round: nil,
          participants: []
        )
    end
  end

  defp reload(socket), do: load(socket, current_params(socket), :keep_forms)

  defp load(socket, params, :keep_forms) do
    editor = socket.assigns[:editor]
    socket = load(socket, params)
    assign(socket, :editor, editor)
  end

  defp selected_round(assigned, raw_id) when is_binary(raw_id) do
    id = parse_id(raw_id)
    Enum.find(assigned, &(&1.id == id))
  end

  # Default selection: prefer a writable round (active, running competition)
  # so the recorder lands where recording is possible; otherwise the first.
  defp selected_round(assigned, _raw) do
    Enum.find(assigned, &(&1.status == :active and &1.competition_status != :closed)) ||
      List.first(assigned)
  end

  # Live round/competition topics; previous selection is unsubscribed so no
  # stale events leak across actor/round switches.
  defp subscribe_round(socket, round) do
    old = socket.assigns[:subscribed]
    new = round && {round.id, round.competition_id}

    if connected?(socket) && old != new && is_tuple(old) do
      Phoenix.PubSub.unsubscribe(CubeMeet.PubSub, Events.round_topic(elem(old, 0)))
      Phoenix.PubSub.unsubscribe(CubeMeet.PubSub, Events.competition_topic(elem(old, 1)))
    end

    if connected?(socket) && new && old != new do
      Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.round_topic(elem(new, 0)))
      Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.competition_topic(elem(new, 1)))
    end

    assign(socket, :subscribed, new)
  end

  defp with_actor(socket, fun) do
    case socket.assigns.current_actor do
      nil -> {:noreply, put_flash(socket, :error, "Vyberte herce.")}
      actor -> fun.(socket, actor)
    end
  end

  defp participant(socket, round_result_id) do
    Enum.find(socket.assigns.participants, &(&1.round_result_id == round_result_id))
  end

  defp loaded?(socket, round_result_id), do: participant(socket, round_result_id) != nil

  defp attempt_in?(participant, attempt_id) do
    Enum.any?(participant.attempts, &(&1.attempt_id == attempt_id))
  end

  defp update_editor(socket, fun) do
    case socket.assigns[:editor] do
      nil -> socket
      editor -> assign(socket, :editor, fun.(editor))
    end
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp parse_id(raw) when is_binary(raw) do
    case Integer.parse(raw) do
      {id, ""} when id > 0 -> id
      _ -> 0
    end
  end

  defp parse_id(id) when is_integer(id), do: id
  defp parse_id(_other), do: 0

  defp current_params(socket), do: Map.get(socket.assigns, :current_params) || %{}

  defp format_label(:average_of_five, count), do: "#{count} pokusů — průměr z #{count} (Ao5)"
  defp format_label(:best_of_three, count), do: "#{count} pokusy — nejlepší ze #{count} (Bo3)"
  defp format_label(:mean_of_three, count), do: "#{count} pokusy — průměr ze #{count} (Mo3)"

  defp format_label(_format, count), do: "#{count} pokusů"

  defp metric_label(:average_of_five), do: "Ao5"
  defp metric_label(:best_of_three), do: "Bo3"
  defp metric_label(:mean_of_three), do: "Mo3"
  defp metric_label(_format), do: "Průměr"

  defp progress_badge(%{recorded: recorded, attempt_count: total}) do
    cond do
      recorded == total -> {"badge badge-success", "Dokončeno (#{recorded}/#{total})"}
      recorded == 0 -> {"badge badge-neutral", "Nezapsáno (0/#{total})"}
      true -> {"badge badge-warning", "Rozpracováno (#{recorded}/#{total})"}
    end
  end

  defp attempt_text(%{status: :dns}), do: "DNS"
  defp attempt_text(%{status: :dnf, time_cs: nil}), do: "DNF"
  defp attempt_text(attempt), do: Presentation.format_time_cs(attempt.time_cs)

  # Plain valid attempts stay clean (dense table); penalties/failures get the
  # DESIGN status badges.
  defp attempt_badge(%{status: :ok, penalty_seconds: 2}), do: {"badge badge-warning", "+2"}
  defp attempt_badge(%{status: :dnf}), do: {"badge badge-error", "DNF"}
  defp attempt_badge(_attempt), do: nil

  defp preview_text(%{modifier: "dns"}), do: "DNS"

  defp preview_text(%{modifier: "dnf", time: time}) do
    if String.trim(time) == "", do: "DNF (bez času)", else: "DNF (čas #{time} se nezapočítává)"
  end

  defp preview_text(%{modifier: modifier, time: time}) do
    case Presentation.parse_time_cs(time) do
      {:ok, cs} ->
        if modifier == "penalty",
          do: Presentation.format_time_cs(cs) <> " (+2 s)",
          else: Presentation.format_time_cs(cs)

      :error ->
        "neplatný vstup"
    end
  end

  defp change_type_label(:created), do: "Zapsáno"
  defp change_type_label(:corrected), do: "Oprava"
  defp change_type_label(_other), do: "Změna"

  defp values_text(values) when is_map(values) do
    case values["status"] do
      "dns" ->
        "DNS"

      "dnf" ->
        if values["time_cs"],
          do: "DNF (#{Presentation.format_time_cs(values["time_cs"])})",
          else: "DNF"

      "ok" ->
        penalty_text(values["time_cs"], values["penalty_seconds"])

      _other ->
        to_string(values)
    end
  end

  defp values_text(_other), do: "—"

  defp penalty_text(nil, _penalty), do: "bez času"
  defp penalty_text(time_cs, 2), do: Presentation.format_time_cs(time_cs) <> " (+2 s)"
  defp penalty_text(time_cs, _penalty), do: Presentation.format_time_cs(time_cs)

  attr :editor, :map, required: true

  # ONE editor for both modes: new attempt (plain panel) and correction
  # (adds the original value, mandatory reason and the authorized audit).
  defp attempt_editor(assigns) do
    ~H"""
    <div
      class="card recorder-panel"
      role="alertdialog"
      aria-label={if @editor.mode == :correct, do: "Potvrzení opravy uloženého pokusu", else: "Zápis nového pokusu"}
    >
      <%= if @editor.mode == :correct do %>
        <h3 style="margin-top: 0;">
          Potvrzení opravy uloženého pokusu
          <span class="pill">{@editor.user_name} • Pokus {@editor.attempt_number}</span>
        </h3>
        <p class="correction-original">
          Původní hodnota: <strong class="tnum">{@editor.original}</strong>
          <span class="muted">→</span>
          nová hodnota: <strong class="tnum">{preview_text(@editor)}</strong>
        </p>
      <% else %>
        <h3 style="margin-top: 0;">Zápis pokusu {@editor.attempt_number} — {@editor.user_name}</h3>
      <% end %>
      <.form
        for={%{}}
        id="attempt-editor-form"
        phx-submit="save-attempt"
        phx-change="form-change"
        class="recorder-form"
      >
        <input type="hidden" name="round_result_id" value={@editor.round_result_id} />
        <%= if @editor.mode == :correct do %>
          <input type="hidden" name="attempt_id" value={@editor.attempt_id} />
        <% else %>
          <input type="hidden" name="attempt_number" value={@editor.attempt_number} />
        <% end %>
        <label class="field-label" for="editor-time">
          <%= if @editor.mode == :correct do %>Nový čas pokusu {@editor.attempt_number}<% else %>Čas pokusu {@editor.attempt_number}<% end %>
        </label>
        <div class="recorder-input-row">
          <input
            type="text"
            inputmode="decimal"
            autocomplete="off"
            id="editor-time"
            name="time"
            value={@editor.time}
            placeholder="6.84"
            class={"recorder-time-input" <> if @editor.error, do: " recorder-time-invalid", else: ""}
            aria-label={"Čas pokusu #{@editor.attempt_number} pro #{@editor.user_name} — sekundy (6.84) nebo minuty (1:02.34)"}
          />
          <div class="recorder-modifiers" role="group" aria-label="Stav pokusu">
            <button
              type="button"
              phx-click="set-modifier"
              phx-value-modifier="ok"
              class={modifier_class(@editor.modifier, "ok")}
              aria-pressed={@editor.modifier == "ok"}
            >OK</button>
            <button
              type="button"
              phx-click="set-modifier"
              phx-value-modifier="penalty"
              class={modifier_class(@editor.modifier, "penalty")}
              aria-pressed={@editor.modifier == "penalty"}
            >+2</button>
            <button
              type="button"
              phx-click="set-modifier"
              phx-value-modifier="dnf"
              class={modifier_class(@editor.modifier, "dnf")}
              aria-pressed={@editor.modifier == "dnf"}
            >DNF</button>
            <button
              type="button"
              phx-click="set-modifier"
              phx-value-modifier="dns"
              class={modifier_class(@editor.modifier, "dns")}
              aria-pressed={@editor.modifier == "dns"}
            >DNS</button>
          </div>
        </div>
        <%= if @editor.mode == :correct do %>
          <label class="field-label" for="editor-reason">Důvod opravy (povinný)</label>
          <input
            type="text"
            name="reason"
            id="editor-reason"
            value={@editor.reason}
            required
            placeholder="Např. chybné čtení času"
            aria-label="Důvod opravy (povinný)"
          />
        <% end %>
        <%= if @editor.error do %>
          <p class="field-error" role="alert">{@editor.error}</p>
        <% end %>
        <%= if @editor.mode == :correct do %>
          <div class="audit-trail">
            <h4>Auditní historie pokusu (skutečná, autorizovaná)</h4>
            <ul>
              <%= for ch <- @editor.history do %>
                <li>
                  <span class="tnum">{format_datetime(ch.changed_at)}</span>
                  — {change_type_label(ch.change_type)}
                  <%= if ch.reason do %> — „{ch.reason}“<% end %>
                  <span class="tnum">: {values_text(ch.previous_values)} → {values_text(ch.new_values)}</span>
                </li>
              <% end %>
              <%= if @editor.history == [] do %>
                <li class="muted">Zatím bez záznamů.</li>
              <% end %>
            </ul>
          </div>
        <% end %>
        <div class="recorder-actions">
          <button type="submit" class={if @editor.mode == :correct, do: "btn btn-primary", else: "btn btn-live"}>
            {if @editor.mode == :correct, do: "Potvrdit změnu", else: "Uložit pokus #{@editor.attempt_number}"}
          </button>
          <button type="button" class="btn" phx-click="cancel-editor">Zrušit</button>
        </div>
        <p class="field-help">
          Čas jako sekundy (6.84) nebo minuty (1:02.34). DNF lze uložit bez času, DNS čas nemá.
        </p>
      </.form>
    </div>
    """
  end

  defp modifier_class(active, modifier) do
    if active == modifier,
      do: "recorder-modifier recorder-modifier-active recorder-modifier-#{modifier}",
      else: "recorder-modifier"
  end
end
