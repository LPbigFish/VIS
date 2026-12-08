defmodule CubeMeetWeb.CatalogLive do
  @moduledoc """
  Public competition catalog (UC06): real DB rows with a basic status
  filter and prev/next pagination over bounded pages (the next page is
  detected by fetching one extra row). Drafts are never public. The demo
  actor is selected in the shared header switcher; this LiveView holds no
  auth.
  """

  use CubeMeetWeb, :live_view

  alias CubeMeet.Competitions
  alias CubeMeetWeb.DemoActor

  @statuses %{"all" => nil, "upcoming" => :published, "running" => :running, "closed" => :closed}
  @default_page_size 12

  @impl true
  def mount(_params, session, socket) do
    {:ok, DemoActor.refresh(socket, %{}, session)}
  end

  @impl true
  def handle_params(params, url, socket) do
    socket = socket |> DemoActor.refresh(params) |> DemoActor.assign_path(url)

    status_key =
      if Map.has_key?(@statuses, params["status"] || ""), do: params["status"], else: "all"

    page_size = normalize_page_size(params["page_size"])
    page = normalize_page(params["page"])

    # One extra row reveals whether a next page exists — no separate count query.
    {:ok, entries} =
      Competitions.list_public_competitions(
        status: Map.get(@statuses, status_key),
        page: page,
        offset: (page - 1) * page_size,
        page_size: page_size + 1
      )

    has_next = length(entries) > page_size
    entries = Enum.slice(entries, 0, page_size)

    {:noreply,
     socket
     |> assign(:params, params)
     |> assign(
       status_key: status_key,
       page: page,
       page_size: page_size,
       entries: entries,
       has_next: has_next
     )}
  end

  @impl true
  def handle_event("set-actor", %{"actor_id" => actor_id}, socket) do
    {:noreply, DemoActor.switch(socket, socket.assigns.params, actor_id)}
  end

  defp page_path(assigns, page) do
    params =
      assigns.params
      |> Map.put("page", Integer.to_string(max(page, 1)))
      |> Map.filter(fn {_k, v} -> v != "" end)
      |> URI.encode_query()

    if params == "", do: "/", else: "/?" <> params
  end

  defp normalize_page(nil), do: 1

  defp normalize_page(raw) do
    case Integer.parse(raw) do
      {page, ""} when page > 0 -> page
      _ -> 1
    end
  end

  defp normalize_page_size(nil), do: @default_page_size

  defp normalize_page_size(raw) do
    case Integer.parse(raw) do
      {size, ""} when size > 0 -> size
      _ -> @default_page_size
    end
  end
end
