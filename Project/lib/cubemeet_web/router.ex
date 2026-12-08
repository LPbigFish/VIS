defmodule CubeMeetWeb.Router do
  use CubeMeetWeb, :router

  defp persist_actor(conn, _opts), do: CubeMeetWeb.ActorSession.persist_actor(conn, [])

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {CubeMeetWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :persist_actor
  end

  scope "/", CubeMeetWeb do
    pipe_through :browser

    get "/souteze/:competition_id/export", ExportController, :show

    live_session :portal,
      session: {CubeMeetWeb.ActorSession, :put, []} do
      live "/", CatalogLive
      live "/souteze/:id", CompetitionLive
      live "/moje-prihlasky", MyRegistrationsLive
      live "/zapis", RecorderLive

      live "/organizace", OrganizerDashboardLive
      live "/organizace/nova", CompetitionFormLive
      live "/organizace/:id/uprava", CompetitionFormLive
      live "/organizace/:id/sprava", OrganizerManageLive
    end
  end
end
