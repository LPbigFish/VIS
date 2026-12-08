defmodule CubeMeetWeb.CompetitionLive do
  @moduledoc """
  Public competition detail (AM4, UC02/UC07/UC10): offered disciplines, live
  free capacity/deadline/state, the selected actor's registration form and
  own-registration status with cancellation, plus per-round results read
  through the SAME public cached read models as the API (`Results` context).
  Subscribes to the competition's existing PubSub topic only while connected
  and refreshes affected state after post-commit events — no polling, no new
  domain events, no private data.
  """

  use CubeMeetWeb, :live_view

  alias CubeMeet.Competitions
  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Registrations
  alias CubeMeet.Results
  alias CubeMeetWeb.DemoActor
  alias CubeMeetWeb.Presentation

  @impl true
  def mount(params, session, socket) do
    socket = DemoActor.refresh(socket, params, session)

    case fetch_competition(params) do
      {:ok, %{competition: competition}} ->
        if connected?(socket) do
          Phoenix.PubSub.subscribe(CubeMeet.PubSub, Events.competition_topic(competition.id))
        end

      {:error, :not_found} ->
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

  def handle_event("register", params, socket) do
    case params["discipline_ids"] do
      ids when is_list(ids) -> submit_registration(socket, ids)
      id when is_binary(id) -> submit_registration(socket, [id])
      _ -> submit_registration(socket, [])
    end
  end

  def handle_event("cancel-registration", %{"id" => id}, socket) do
    actor = socket.assigns.current_actor

    cond do
      is_nil(actor) ->
        {:noreply, put_flash(socket, :error, "Vyberte herece, jehož přihlášku chcete zrušit.")}

      true ->
        case Registrations.cancel_registration(actor.id, parse_id(id)) do
          {:ok, _registration} ->
            {:noreply,
             socket
             |> put_flash(:info, "Přihláška byla zrušena.")
             |> load(current_params(socket))}

          {:error, reason} ->
            {:noreply,
             socket
             |> put_flash(:error, cancel_error(reason))
             |> load(current_params(socket))}
        end
    end
  end

  @impl true
  def handle_info({_event, _payload}, socket) do
    # Any post-commit event on this competition's topic — refresh the public
    # state; the contexts re-read current data (PubSub is lossy by design).
    {:noreply, load(socket, current_params(socket))}
  end

  defp load(socket, params) do
    socket = DemoActor.refresh(socket, params)

    case fetch_competition(params) do
      {:error, :not_found} ->
        socket
        |> assign(:state, :not_found)
        |> assign(:current_params, params)

      {:ok, %{competition: competition} = detail} ->
        rounds = Competitions.list_rounds(competition.id)
        results = competition_results(competition.id)
        my_registration = my_registration(socket.assigns.current_actor, competition.id)

        socket
        |> assign(:state, :ready)
        |> assign(:detail, detail)
        |> assign(:competition, competition)
        |> assign(:rounds, elem(rounds, 1))
        |> assign(:results, results)
        |> assign(:my_registration, my_registration)
        |> assign(:current_params, params)
    end
  end

  defp fetch_competition(%{"id" => id}) do
    case Integer.parse(id) do
      {int, ""} when int > 0 -> Competitions.get_public_competition(int)
      _ -> {:error, :not_found}
    end
  end

  defp fetch_competition(_params), do: {:error, :not_found}

  defp competition_results(competition_id) do
    case Results.competition_results(competition_id) do
      {:ok, %{data: data}} -> data
      {:error, _} -> nil
    end
  end

  # The actor's OWN registration for this competition (status visible in the
  # detail form); a visitor sees none — never another user's registration.
  defp my_registration(nil, _competition_id), do: nil

  defp my_registration(actor, competition_id) do
    {:ok, registrations} = Registrations.list_user_registrations(actor.id)

    Enum.find(registrations, &(&1.competition_id == competition_id))
  end

  defp submit_registration(socket, raw_ids) do
    %{competition: competition} = socket.assigns.detail
    actor = socket.assigns.current_actor

    cond do
      is_nil(actor) ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "Registrace je jen pro vybraného herece — nahoře vyberte soutěžícího."
         )}

      true ->
        ids = Enum.flat_map(raw_ids, &parse_ids/1)

        case Registrations.submit_registration(actor.id, competition.id, ids) do
          {:ok, _registration} ->
            {:noreply,
             socket
             |> put_flash(:info, "Přihláška odeslána — čeká na schválení organizátorem.")
             |> load(current_params(socket))}

          {:error, reason} ->
            {:noreply,
             socket
             |> put_flash(:error, Presentation.error_message(reason))
             |> load(current_params(socket))}
        end
    end
  end

  defp cancel_error(%Ecto.Changeset{} = changeset) do
    case changeset.errors[:status] do
      {message, _} -> "Přihlášku nelze zrušit: " <> message
      _ -> Presentation.error_message(:forbidden)
    end
  end

  defp cancel_error(reason), do: Presentation.error_message(reason)

  defp parse_ids(raw) do
    case Integer.parse(raw) do
      {id, ""} when id > 0 -> [id]
      _ -> []
    end
  end

  defp parse_id(raw) do
    case Integer.parse(raw) do
      {id, ""} when id > 0 -> id
      _ -> 0
    end
  end

  # Czech round-format labels (Mo3 must never show as Ao5 or Bo3).
  defp format_pill(:average_of_five), do: "Průměr z 5"
  defp format_pill(:best_of_three), do: "Nejlepší ze 3"
  defp format_pill(:mean_of_three), do: "Průměr ze 3"
  defp format_pill(_format), do: "Kolo"

  defp format_metric_header(:average_of_five), do: "Průměr (Ao5)"
  defp format_metric_header(:best_of_three), do: "Nejlepší ze 3"
  defp format_metric_header(:mean_of_three), do: "Průměr (Mo3)"
  defp format_metric_header(_format), do: "Průměr"

  # The headline metric: Ao5/Mo3 rank by the average column, Bo3 by the best.
  defp metric_value(:best_of_three, entry), do: entry.best_time_cs
  defp metric_value(_average_format, entry), do: entry.average_time_cs

  defp current_params(socket), do: Map.get(socket.assigns, :current_params) || %{}
end
