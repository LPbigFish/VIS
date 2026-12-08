defmodule CubeMeet.Accounts do
  @moduledoc """
  Demo users
  """

  import Ecto.Query

  alias CubeMeet.Accounts.User
  alias CubeMeet.Repo

  @type user :: User.t()

  @typedoc "Demo actor selection"
  @type actor :: user() | pos_integer()

  @doc """
  Trusted provisioning.
  """
  @spec create_user(map()) :: {:ok, user()} | {:error, Ecto.Changeset.t()}
  def create_user(attrs) do
    %User{}
    |> User.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Resolves the current demo actor by submitted/stored id.
  """
  @spec get_actor(actor()) :: {:ok, user()} | {:error, :not_found | :invalid_actor}
  def get_actor(%User{id: id}), do: get_actor(id)

  def get_actor(id) when is_integer(id) and id > 0 do
    case Repo.get(User, id) do
      %User{} = user -> {:ok, user}
      nil -> {:error, :not_found}
    end
  end

  def get_actor(_other), do: {:error, :invalid_actor}

  @doc "All demo users, ordered by id (actor switcher list)."
  @spec list_users() :: [user()]
  def list_users, do: Repo.all(from u in User, order_by: u.id)

  @doc """
  Fetches a user by id.
  """
  @spec get_user!(pos_integer()) :: user()
  def get_user!(id), do: Repo.get!(User, id)

  @doc "Fetches a user by normalized email."
  @spec get_user_by_email(String.t()) :: user() | nil
  def get_user_by_email(email) when is_binary(email),
    do: Repo.get_by(User, email: normalize_email(email))

  @doc "Public serialization of a user; no auth/credential fields exist (AM3)."
  @spec serialize_user(user()) :: %{
          required(:id) => pos_integer(),
          required(:name) => String.t(),
          required(:email) => String.t(),
          required(:can_organize) => boolean()
        }
  def serialize_user(%User{} = user) do
    %{
      id: user.id,
      name: user.name,
      email: user.email,
      can_organize: user.can_organize
    }
  end

  defp normalize_email(email), do: email |> String.trim() |> String.downcase()
end
