defmodule CubeMeet.Results.Export do
  @moduledoc """
  Persistent final-results JSON file — the second storage beside SQLite.

  `write/1` builds the whitelisted public payload from the existing
  competition results snapshot (`PublicQuery.competition_snapshot/1` — no
  second computation of results) and stores it atomically: JSON bytes go to
  a temporary file in the configured directory, which is then renamed over
  the final name, so a partially written file can never become visible and
  a repeated export of the same final version simply replaces the complete
  file. Export failures are returned, never raised, and never write to the
  database.

  `read/1` (via `Results.saved_export/1`) only reads an already-saved file
  back for download — it never creates anything.
  """

  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Results.PublicQuery

  @format_version 1

  @doc "Version of the export JSON format (first field of every export)."
  def format_version, do: @format_version

  @doc "Configured export directory (`Application.get_env(:cubemeet, :export_dir)`)."
  @spec dir() :: String.t()
  def dir do
    Application.get_env(:cubemeet, :export_dir, "exports")
  end

  @doc """
  Server-derived file name from the validated DB identity and version —
  user input never forms a filesystem path.
  """
  @spec filename(pos_integer(), pos_integer()) :: String.t()
  def filename(competition_id, data_version)
      when is_integer(competition_id) and competition_id > 0 do
    "competition-#{competition_id}-v#{data_version}.json"
  end

  @doc """
  Atomically writes the export for a CLOSED competition. Returns
  `{:ok, %{path, filename, data_version}}` or `{:error, {:storage, reason}}`
  (its own temporary file is cleaned up on failure).
  """
  @spec write(Competition.t()) ::
          {:ok, %{path: String.t(), filename: String.t(), data_version: pos_integer()}}
          | {:error, {:storage, term()}}
  def write(%Competition{status: :closed} = competition) do
    dir = dir()
    filename = filename(competition.id, competition.data_version)
    path = Path.join(dir, filename)
    tmp = Path.join(dir, "." <> filename <> ".tmp-#{System.unique_integer([:positive])}")

    with :ok <- mkdir(dir),
         :ok <- write_tmp(tmp, body(competition)),
         :ok <- rename(tmp, path) do
      {:ok, %{path: path, filename: filename, data_version: competition.data_version}}
    else
      {:error, reason} ->
        File.rm(tmp)
        {:error, {:storage, reason}}
    end
  end

  # Whitelisted payload: export format version, competition identity +
  # data version, unambiguous time units, and the public disciplines,
  # rounds, competitors, times, rankings and result statuses. No e-mails,
  # capabilities, private fields or audit data.
  defp body(competition) do
    {:ok, %{version: data_version, data: snapshot}} =
      PublicQuery.competition_snapshot(competition.id)

    payload = %{
      format_version: @format_version,
      time_unit: "centiseconds",
      competition: %{
        id: competition.id,
        name: competition.name,
        status: Atom.to_string(competition.status),
        data_version: data_version,
        results_published_at: competition.results_published_at
      },
      disciplines: snapshot.disciplines
    }

    Jason.encode!(payload) <> "\n"
  end

  defp mkdir(dir) do
    case File.mkdir_p(dir) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp write_tmp(tmp, body) do
    case File.write(tmp, body) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp rename(tmp, path) do
    case File.rename(tmp, path) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
