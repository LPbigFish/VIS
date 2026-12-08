defmodule CubeMeet.Accounts.User do
  @moduledoc """
  Demo user.
  """

  use Ecto.Schema

  import Ecto.Changeset

  schema "users" do
    field :name, :string
    field :email, :string
    field :can_organize, :boolean, default: false

    timestamps(type: :utc_datetime)
  end

  @doc "Trusted provisioning changeset (seeds / demo tooling)."
  def changeset(user, attrs) do
    user
    |> cast(attrs, [:name, :email, :can_organize])
    |> validate_required([:name, :email])
    |> validate_email()
  end

  defp validate_email(changeset) do
    changeset
    |> update_change(:email, &normalize_email/1)
    |> validate_format(:email, ~r/^[!-~]+@[!-~]+$/,
      message: "must be an address with the @ sign and no spaces"
    )
    |> validate_length(:email, max: 160)
    |> unique_constraint(:email)
    |> unique_constraint(:email, name: :users_canonical_email_index)
  end

  defp normalize_email(email) when is_binary(email),
    do: email |> String.trim() |> String.downcase()

  defp normalize_email(email), do: email
end
