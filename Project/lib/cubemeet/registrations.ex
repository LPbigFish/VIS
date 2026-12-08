defmodule CubeMeet.Registrations do
  @moduledoc """
  Public registration interface
  """

  alias CubeMeet.Accounts
  alias CubeMeet.Accounts.User
  alias CubeMeet.Competitions.Competition
  alias CubeMeet.Registrations.{Registration, RegistrationQuery, RegistrationService}
  alias CubeMeet.Repo

  @doc """
  Submits a registration for a published, open competition.
  """
  @spec submit_registration(User.t() | pos_integer(), pos_integer(), list()) ::
          {:ok, Registration.t()}
          | {:error,
             :not_found
             | :registration_closed
             | :duplicate_registration
             | :invalid_disciplines
             | :invalid_actor
             | :competition_full}
  def submit_registration(actor, competition_id, discipline_ids),
    do: RegistrationService.submit(actor, competition_id, discipline_ids)

  @doc """
  Approves a pending registration.
  """
  @spec approve_registration(User.t() | pos_integer(), pos_integer()) ::
          {:ok, Registration.t()}
          | {:error, Ecto.Changeset.t() | :not_found | :forbidden | :invalid_actor}
  def approve_registration(actor, registration_id),
    do: RegistrationService.approve(actor, registration_id)

  @doc "Rejects a pending registration."
  @spec reject_registration(User.t() | pos_integer(), pos_integer(), term()) ::
          {:ok, Registration.t()}
          | {:error, Ecto.Changeset.t() | :not_found | :forbidden | :invalid_actor}
  def reject_registration(actor, registration_id, reason),
    do: RegistrationService.reject(actor, registration_id, reason)

  @doc "Cancels the actor's own registration and frees approved capacity."
  @spec cancel_registration(User.t() | pos_integer(), pos_integer()) ::
          {:ok, Registration.t()}
          | {:error, Ecto.Changeset.t() | :not_found | :forbidden | :invalid_actor}
  def cancel_registration(actor, registration_id),
    do: RegistrationService.cancel(actor, registration_id)

  @doc "An organizer's registrations for one owned competition, with users."
  @spec list_competition_registrations(User.t() | pos_integer(), pos_integer()) ::
          {:ok, [Registration.t()]}
          | {:error, :not_found | :forbidden | :invalid_actor}
  def list_competition_registrations(actor, competition_id) do
    with {:ok, user} <- Accounts.get_actor(actor),
         %Competition{organizer_id: organizer_id} = competition <-
           Repo.get(Competition, competition_id) do
      if organizer_id == user.id,
        do: {:ok, RegistrationQuery.for_competition(competition.id) |> Repo.all()},
        else: {:error, :forbidden}
    else
      nil -> {:error, :not_found}
      {:error, _reason} = error -> error
    end
  end

  @doc "One user's own registrations across competitions (public read)."
  @spec list_user_registrations(User.t() | pos_integer()) ::
          {:ok, [Registration.t()]} | {:error, :invalid_actor | :not_found}
  def list_user_registrations(actor) do
    with {:ok, user} <- Accounts.get_actor(actor) do
      {:ok, RegistrationQuery.for_user(user.id) |> Repo.all()}
    end
  end
end
