defmodule CubeMeetWeb.DemoActor do
  @moduledoc """
  Shared LiveView plumbing for the explicit demo-actor switcher.
  """

  import Phoenix.Component, only: [assign: 3]
  import Phoenix.LiveView, only: [redirect: 2]

  alias CubeMeet.Accounts

  @visitor "visitor"

  @doc "Re-assigns the current demo actor and switcher users."
  @spec refresh(Phoenix.LiveView.Socket.t(), map(), map() | nil) :: Phoenix.LiveView.Socket.t()
  def refresh(socket, params, session \\ nil)

  def refresh(socket, params, session) do
    raw =
      cond do
        is_binary(params["actor_id"]) -> params["actor_id"]
        session != nil -> stored_raw(session)
        true -> Map.get(socket.assigns, :actor_id) || @visitor
      end

    {actor, id, notice} = resolve_raw(raw)

    socket
    |> assign(:current_actor, actor)
    |> assign(:actor_id, id)
    |> assign(:actor_notice, notice)
    |> assign(:demo_users, Accounts.list_users())
  end

  @doc "Assigns the current request path (used by the actor switcher)."
  @spec assign_path(Phoenix.LiveView.Socket.t(), String.t()) :: Phoenix.LiveView.Socket.t()
  def assign_path(socket, url) when is_binary(url) do
    assign(socket, :current_path, URI.parse(url).path || "/")
  end

  def assign_path(socket, _url), do: assign(socket, :current_path, "/")

  @doc """
  Switches the demo actor with an ordinary FULL page redirect to the current
  path (other scalar params preserved) carrying `actor_id`. A real browser
  navigation is required: the `:browser` pipeline's `persist_actor` plug then
  writes the signed session cookie on that request and the LiveView mounts
  with a fresh session and subscriptions — the selection survives subsequent
  ordinary links, reloads and deep links (AM3/T8.1). Same-session
  `push_navigate` would remount in place over the stale socket session and
  never reaches the plug.
  """
  @spec switch(Phoenix.LiveView.Socket.t(), map(), String.t()) :: Phoenix.LiveView.Socket.t()
  def switch(socket, params, actor_value) do
    query =
      params
      |> Map.filter(fn {_key, value} -> is_binary(value) and value != "" end)
      |> Map.drop(["actor_id"])
      |> Map.put("actor_id", normalize_input(actor_value))
      |> URI.encode_query()

    path = Map.get(socket.assigns, :current_path) || "/"
    redirect(socket, to: path <> "?" <> query)
  end

  # URL value wins; the session seeds the initial mount and the current
  # assigns keep the choice across patches.
  defp stored_raw(session) do
    case session["actor_id"] do
      id when is_integer(id) -> Integer.to_string(id)
      _ -> @visitor
    end
  end

  defp resolve_raw(@visitor), do: {nil, @visitor, nil}

  defp resolve_raw(raw) do
    case Integer.parse(raw) do
      {int, ""} when int > 0 ->
        case Accounts.get_actor(int) do
          {:ok, user} ->
            {user, raw, nil}

          {:error, _} ->
            {nil, @visitor, "Vybraný herec už neexistuje — pokračujte jako návštěvník."}
        end

      _ ->
        {nil, @visitor, "Neznámý herec — pokračujte jako návštěvník."}
    end
  end

  defp normalize_input(""), do: @visitor
  defp normalize_input(value), do: value
end
