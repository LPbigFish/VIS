defmodule CubeMeetWeb.OrganizerDashboardLive do
  @moduledoc """
  Owner console overview (AM4): the selected actor's OWN competitions in ALL
  states — drafts included — with direct edit/manage navigation. Non-organizer
  actors get an explicit blocked panel; ownership/capability rules are always
  re-checked by the contexts on every operation.
  """

  use CubeMeetWeb, :organizer_live_view

  alias CubeMeet.Competitions
  alias CubeMeetWeb.DemoActor

  @impl true
  def mount(_params, session, socket) do
    {:ok, DemoActor.refresh(socket, %{}, session)}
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

  defp load(socket, params) do
    socket = DemoActor.refresh(socket, params)
    actor = socket.assigns.current_actor

    own =
      cond do
        is_nil(actor) ->
          {:visitor, []}

        not actor.can_organize ->
          {:not_organizer, []}

        true ->
          case Competitions.list_own_competitions(actor.id) do
            {:ok, competitions} -> {:ok, competitions}
            {:error, _} -> {:error, []}
          end
      end

    {access, competitions} = own

    socket
    |> assign(:console_section, "dashboard")
    |> assign(:page_title, "Správa soutěží")
    |> assign(:access, access)
    |> assign(:competitions, competitions)
    |> assign(:current_params, params)
  end

  defp current_params(socket), do: Map.get(socket.assigns, :current_params) || %{}
end
