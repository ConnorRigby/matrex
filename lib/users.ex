defmodule Matrex.Users do
  import Ecto.Query, warn: false
  alias Matrex.Repo
  alias Matrex.User

  def create_or_update_user(user_id, attrs) do
    attrs = Map.put(attrs, :user_id, user_id)

    %User{}
    |> User.changeset(attrs)
    |> Repo.insert!(
      on_conflict: {:replace, [:updated_at]},
      conflict_target: :user_id
    )
  end
end
