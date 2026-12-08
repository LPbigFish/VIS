defmodule CubeMeet.Repo do
  @moduledoc """
  The authoritative SQLite data store.
  """

  use Ecto.Repo,
    otp_app: :cubemeet,
    adapter: Ecto.Adapters.SQLite3

  @spec immediate_transaction(fun() | Ecto.Multi.t(), Keyword.t()) ::
          {:ok, any()} | {:error, any()}
  def immediate_transaction(fun_or_multi, opts \\ []) do
    transaction(fun_or_multi, Keyword.put(opts, :mode, :immediate))
  end

  @spec service_transaction((-> {:ok, any()} | {:error, any()})) ::
          {:ok, any()} | {:error, any()}
  def service_transaction(fun) do
    immediate_transaction(fn ->
      case fun.() do
        {:ok, value} -> value
        {:error, reason} -> rollback(reason)
      end
    end)
  rescue
    e in Exqlite.Error ->
      if Exception.message(e) =~ "database is locked",
        do: {:error, :database_busy},
        else: reraise(e, __STACKTRACE__)
  end
end
