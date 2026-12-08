defmodule CubeMeet.Registrations.RegistrationQuery do
  @moduledoc """
  Named queries for registration reads: capacity accounting and the two
  listing views used by future controllers/LiveViews (§17).
  """

  import Ecto.Query

  alias CubeMeet.Registrations.Registration

  @doc "Count of approved registrations for a competition (capacity basis)."
  @spec approved_count(pos_integer()) :: Ecto.Query.t()
  def approved_count(competition_id) do
    from(r in Registration,
      where: r.competition_id == ^competition_id and r.status == :approved,
      select: count()
    )
  end

  @doc "All registrations of one competition with their competitors."
  @spec for_competition(pos_integer()) :: Ecto.Query.t()
  def for_competition(competition_id) do
    from(r in Registration,
      where: r.competition_id == ^competition_id,
      order_by: [asc: r.id],
      preload: :user
    )
  end

  @doc "One user's own registrations across competitions, newest first."
  @spec for_user(pos_integer()) :: Ecto.Query.t()
  def for_user(user_id) do
    from(r in Registration,
      where: r.user_id == ^user_id,
      order_by: [desc: r.id],
      preload: :competition
    )
  end
end
