defmodule CubeMeetWeb.ActorSession do
  @moduledoc """
  AM3 demo-actor persistence for the browser UI.
  """

  @visitor "visitor"

  @doc "Router pipeline plug: persists `?actor_id=` into the session cookie."
  @spec persist_actor(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def persist_actor(conn, _opts) do
    case conn.query_params["actor_id"] do
      nil -> conn
      value -> Plug.Conn.put_session(conn, "actor_id", normalize(value))
    end
  end

  @doc """
  `live_session` session MFA (invoked with the conn at render time): the
  LiveView session = the persisted session plus the URL override.
  """
  @spec put(Plug.Conn.t()) :: map()
  def put(%Plug.Conn{} = conn) do
    apply_value(Plug.Conn.get_session(conn), conn.query_params["actor_id"])
  end

  # :keep keeps the persisted selection; otherwise store int or nil (visitor)
  defp apply_value(session, nil), do: session
  defp apply_value(session, value), do: Map.put(session, "actor_id", normalize(value))

  defp normalize(@visitor), do: nil

  defp normalize(value) do
    case Integer.parse(value) do
      {id, ""} when id > 0 -> id
      _ -> nil
    end
  end
end
