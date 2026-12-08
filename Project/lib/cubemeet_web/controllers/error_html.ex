defmodule CubeMeetWeb.ErrorHTML do
  @moduledoc """
  Minimal HTML error pages (404/500). Missing or malformed
  resources.
  """

  use CubeMeetWeb, :html

  def render(template, _assigns) do
    case template do
      "404.html" ->
        page(
          "Stránka nenalezena",
          "Požadovaná soutěž nebo stránka neexistuje, případně není veřejná."
        )

      "500.html" ->
        page("Chyba serveru", "Něco se pokazilo na naší straně. Zkuste akci opakovat.")

      _ ->
        page("Chyba", "Vyskytla se neočekávaná chyba.")
    end
  end

  defp page(title, body) do
    """
    <!DOCTYPE html>
    <html lang="cs">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>#{title} · CubeMeet</title>
      </head>
      <body style="font-family: system-ui, sans-serif; padding: 2rem;">
        <h1>#{title}</h1>
        <p>#{body}</p>
        <p><a href="/">Zpět na veřejný portál</a></p>
      </body>
    </html>
    """
  end
end
