defmodule CubeMeetWeb.ExportController do
  @moduledoc """
  Browser GET download of an already-saved final-results JSON export
  """

  use CubeMeetWeb, :controller

  alias CubeMeet.Results

  def show(conn, %{"competition_id" => id}) do
    case Results.saved_export(id(id)) do
      {:ok, %{path: path, filename: filename}} ->
        send_download(conn, {:file, path},
          filename: filename,
          content_type: "application/json"
        )

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> put_root_layout(false)
        |> put_view(CubeMeetWeb.ErrorHTML)
        |> render("404.html")
    end
  end

  defp id(id) when is_binary(id) do
    case Integer.parse(id) do
      {int, ""} when int > 0 -> int
      _ -> nil
    end
  end

  defp id(id) when is_integer(id) and id > 0, do: id
  defp id(_other), do: nil
end
