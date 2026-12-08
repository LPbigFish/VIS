defmodule CubeMeetWeb.MyRegistrationsLive do
  @moduledoc """
  The selected actor's own registrations across competitions (UC07) with
  cancellation, plus the actor's result history (UC10 `Results.user_results`)
  distinguishing provisional/final outcomes. Subscribes to the actor's
  existing user PubSub topic only while connected; switching actors
  unsubscribes the previous topic — private data is always re-read fresh for
  the CURRENT actor.
  """

  use CubeMeetWeb, :live_view

  alias CubeMeet.Infrastructure.Events
  alias CubeMeet.Registrations
  alias CubeMeet.Results
  alias CubeMeetWeb.DemoActor
  alias CubeMeetWeb.Presentation

  @impl true
  def mount(_params, session, socket) do
    socket = DemoActor.refresh(socket, %{}, session)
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

  def handle_event("cancel-registration", %{"id" => id}, socket) do
    actor = socket.assigns.current_actor

    if is_nil(actor) do
      {:noreply, put_flash(socket, :error, "Nejprve vyberte herece.")}
    else
      case Registrations.cancel_registration(actor.id, parse_id(id)) do
        {:ok, _registration} ->
          {:noreply,
           socket
           |> put_flash(:info, "Přihláška byla zrušena.")
           |> load(current_params(socket))}

        {:error, reason} ->
          {:noreply,
           socket
           |> put_flash(:error, Presentation.error_message(reason))
           |> load(current_params(socket))}
      end
    end
  end

  @impl true
  def handle_info({_event, _payload}, socket) do
    {:noreply, load(socket, current_params(socket))}
  end

  defp load(socket, params) do
    socket = DemoActor.refresh(socket, params)
    actor = socket.assigns.current_actor

    # Keep exactly the CURRENT actor's topic subscribed while connected.
    if connected?(socket), do: subscribe_user_topic(socket, actor)

    registrations =
      if actor do
        case Registrations.list_user_registrations(actor.id) do
          {:ok, registrations} -> registrations
          {:error, _} -> []
        end
      else
        []
      end

    history =
      if actor do
        case Results.user_results(actor.id) do
          {:ok, results} -> results
          {:error, _} -> []
        end
      else
        []
      end

    socket
    |> assign(:registrations, registrations)
    |> assign(:history, history)
    |> assign(:current_params, params)
  end

  defp subscribe_user_topic(socket, actor) do
    previous = Map.get(socket.assigns, :subscribed_topic)
    topic = actor && Events.user_topic(actor.id)

    if previous != topic do
      if previous, do: Phoenix.PubSub.unsubscribe(CubeMeet.PubSub, previous)
      if topic, do: Phoenix.PubSub.subscribe(CubeMeet.PubSub, topic)
    end

    assign(socket, :subscribed_topic, topic)
  end

  defp parse_id(raw) do
    case Integer.parse(raw) do
      {id, ""} when id > 0 -> id
      _ -> 0
    end
  end

  defp current_params(socket), do: Map.get(socket.assigns, :current_params) || %{}
end
