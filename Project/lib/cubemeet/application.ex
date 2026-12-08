defmodule CubeMeet.Application do
  @moduledoc """
  CubeMeet OTP application.
  """

  use Application

  import Cachex.Spec, only: [expiration: 1]

  @impl true
  def start(_type, _args) do
    children = [
      CubeMeetWeb.Telemetry,
      CubeMeet.Repo,
      {Ecto.Migrator,
       repos: Application.fetch_env!(:cubemeet, :ecto_repos), skip: skip_migrations?()},
      {Phoenix.PubSub, name: CubeMeet.PubSub},
      Cachex.child_spec(Keyword.merge([name: cache_name()], cache_options())),
      CubeMeet.Infrastructure.ResultsObserver,
      CubeMeetWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: CubeMeet.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp cache_name, do: Application.get_env(:cubemeet, :results_cache_name, :results_cache)

  defp cache_options do
    [
      expiration:
        expiration(
          default:
            :cubemeet
            |> Application.get_env(:results_cache, [])
            |> Keyword.get(:ttl_ms, :timer.seconds(60))
        )
    ]
  end

  @impl true
  def config_change(changed, _new, removed) do
    CubeMeetWeb.Endpoint.config_change(changed, removed)
    :ok
  end

  defp skip_migrations?() do
    # By default, sqlite migrations are run when using a release
    System.get_env("RELEASE_NAME") == nil
  end
end
