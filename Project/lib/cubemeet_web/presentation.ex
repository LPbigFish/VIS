defmodule CubeMeetWeb.Presentation do
  @moduledoc """
  Read-only presentation helpers shared by the public portal and organizer
  console
  """

  @doc "Integer centiseconds → official cubing notation (12.34 / 1:02.34)."
  @spec format_time_cs(term()) :: String.t()
  def format_time_cs(nil), do: "—"

  def format_time_cs(cs) when is_integer(cs) and cs >= 0 do
    minutes = div(cs, 6000)
    seconds = div(rem(cs, 6000), 100)
    hundredths = rem(cs, 100)

    if minutes > 0 do
      :io_lib.format("~B:~2..0B.~2..0B", [minutes, seconds, hundredths]) |> IO.iodata_to_binary()
    else
      :io_lib.format("~B.~2..0B", [seconds, hundredths]) |> IO.iodata_to_binary()
    end
  end

  def format_time_cs(_other), do: "—"

  @max_time_cs 99 * 6_000 + 5_999

  @doc """
  Strict bounded time input
  """
  @spec parse_time_cs(term()) :: {:ok, pos_integer()} | :error
  def parse_time_cs(raw) when is_binary(raw) do
    case raw |> String.trim() |> String.replace(",", ".") do
      "" -> :error
      text -> parse_time(text)
    end
  end

  def parse_time_cs(_other), do: :error

  defp parse_time(text) do
    case String.split(text, ":") do
      [sec] -> seconds_cs(sec)
      [min, sec] -> minute_seconds_cs(min, sec)
      _other -> :error
    end
  end

  defp minute_seconds_cs(min, sec) do
    with {:ok, m} <- whole_digits(min),
         {:ok, s} <- seconds_cs(sec),
         true <- s < 6_000,
         total = m * 6_000 + s,
         true <- total <= @max_time_cs do
      {:ok, total}
    else
      _ -> :error
    end
  end

  defp seconds_cs(sec) do
    case String.split(sec, ".", parts: 2) do
      [whole, frac] ->
        with {:ok, w} <- whole_digits(whole),
             true <- frac != "" and byte_size(frac) <= 2 and whole_digits?(frac),
             total = w * 100 + String.to_integer(String.pad_trailing(frac, 2, "0")),
             true <- total > 0 and total <= @max_time_cs do
          {:ok, total}
        else
          _ -> :error
        end

      [whole] ->
        with {:ok, w} <- whole_digits(whole),
             true <- w > 0 and w * 100 <= @max_time_cs do
          {:ok, w * 100}
        else
          _ -> :error
        end
    end
  end

  defp whole_digits(value) do
    if whole_digits?(value), do: {:ok, String.to_integer(value)}, else: :error
  end

  defp whole_digits?(value), do: value != "" and String.match?(value, ~r/\A[0-9]+\z/)

  @doc "Ranking → `#N"
  @spec format_ranking(term()) :: String.t()
  def format_ranking(nil), do: "—"
  def format_ranking(rank) when is_integer(rank), do: "#" <> Integer.to_string(rank)
  def format_ranking(_other), do: "—"

  @doc "utc_datetime → `D. M. YYYY H:MM`"
  @spec format_datetime(term()) :: String.t()
  def format_datetime(nil), do: "—"

  def format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%-d. %-m. %Y %H:%M")
  end

  def format_datetime(_other), do: "—"

  @doc "Czech labels of stored domain states (no invented states)."
  @spec status_label(atom() | String.t()) :: String.t()
  def status_label(:draft), do: "Koncept"
  def status_label(:published), do: "Nadcházející"
  def status_label(:running), do: "Probíhá"
  def status_label(:closed), do: "Uzavřena"
  def status_label(:pending), do: "Čeká na schválení"
  def status_label(:approved), do: "Schválena"
  def status_label(:rejected), do: "Zamítnuta"
  def status_label(:cancelled), do: "Zrušena"
  def status_label(:scheduled), do: "Naplánováno"
  def status_label(:active), do: "Probíhá kolo"
  def status_label(:complete), do: "Hotovo"
  def status_label(:dnf), do: "DNF"
  def status_label(:dns), do: "DNS"
  def status_label(:provisional), do: "Prozatímní"
  def status_label(:final), do: "Finální"
  def status_label(other) when is_atom(other), do: Atom.to_string(other)
  def status_label(other) when is_binary(other), do: other

  # Result statuses of one round
  def result_status_label(:pending), do: "Bez pokusů"
  def result_status_label(:in_progress), do: "Rozpracováno"
  def result_status_label(status), do: status_label(status)

  @doc "CSS class of a stored status badge per the DESIGN status roles."
  @spec badge_class(atom() | String.t()) :: String.t()
  def badge_class(:running), do: "badge badge-live"
  def badge_class(:active), do: "badge badge-live"
  def badge_class(:published), do: "badge badge-upcoming"
  def badge_class(:approved), do: "badge badge-success"
  def badge_class(:complete), do: "badge badge-success"
  def badge_class(:final), do: "badge badge-success"
  def badge_class(:pending), do: "badge badge-warning"
  def badge_class(:draft), do: "badge badge-warning"
  def badge_class(:rejected), do: "badge badge-error"
  def badge_class(:dnf), do: "badge badge-error"
  def badge_class(:dns), do: "badge badge-neutral"
  def badge_class(:closed), do: "badge badge-neutral"
  def badge_class(:cancelled), do: "badge badge-neutral"
  def badge_class(_other), do: "badge badge-neutral"

  @doc "Map of an error atom → Czech user feedback (context errors verbatim)."
  @spec error_message(atom() | nil) :: String.t()
  def error_message(:registration_closed), do: "Registrace je již uzavřená."
  def error_message(:duplicate_registration), do: "Přihláška už existuje."
  def error_message(:competition_full), do: "Kapacita soutěže je naplněná."
  def error_message(:invalid_disciplines), do: "Vyberte alespoň jednu nabízenou disciplínu."
  def error_message(:forbidden), do: "Nemáte oprávnění k této akci."
  def error_message(:not_found), do: "Nenalezeno."
  def error_message(:not_draft), do: "Akce je možná jen u konceptu."
  def error_message(:pending_registrations), do: "Nejprve rozhodněte o čekajících přihláškách."
  def error_message(:round_not_scheduled), do: "Kolo není v naplánovaném stavu."
  def error_message(:round_not_active), do: "Kolo není aktivní."
  def error_message(:round_not_closed), do: "Kolo není uzavřené."
  def error_message(:round_incomplete), do: "Kolo nemá kompletní výsledky."
  def error_message(:competition_not_open), do: "Soutěž není otevřená."
  def error_message(:competition_closed), do: "Soutěž je už uzavřená."

  def error_message(:stale_version),
    do: "Data se mezitím změnila — náhled byl aktualizován, opakujte potvrzení."

  def error_message(:invalid_version), do: "Chybí verze náhledu."
  def error_message(:round_closed), do: "Kolo je už uzavřené."
  def error_message(:database_busy), do: "Databáze je zaneprázdněná — zkuste akci znovu."
  def error_message(:invalid_actor), do: "Neplatný herec."
  def error_message(_other), do: "Akci se nepodařilo provést."

  @error_translations %{
    "can't be blank" => "Povinné pole.",
    "is invalid" => "Neplatná hodnota.",
    "must be greater than %{number}" => "Musí být větší než %{number}.",
    "starts_at must precede ends_at" => "Začátek musí předcházet konci soutěže.",
    "registration_deadline must not be after starts_at" =>
      "Uzávěrka registrací nesmí být po začátku soutěže.",
    "at least one discipline is required" => "Vyberte alespoň jednu disciplínu.",
    "contains unknown disciplines" => "Mezi vybranými disciplínami je neznámá položka.",
    "competition is not a draft" => "Koncept už není v konceptovém stavu.",
    "invalid transition from pending" => "Neplatný přechod stavu.",
    "registration period is closed" => "Registrační okno je už uzavřené."
  }

  @doc "Czech text of a stored changeset error message (unknown stay verbatim)."
  @spec translate_error(term()) :: String.t()
  def translate_error(message) when is_binary(message) do
    Map.get(@error_translations, message, message)
  end

  def translate_error(message) when is_function(message),
    do: translate_error(message.())

  def translate_error(_other), do: "Neplatná hodnota."
end
