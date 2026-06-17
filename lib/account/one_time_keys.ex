defmodule Matrex.Account.OneTimeKeys do
  use Ecto.Schema
  # import Ecto.Changeset

  schema "one_time_keys" do
    field(:data, :binary)
  end

  # def changeset(one_time_keys, attrs) do
  #   one_time_keys
  #   |> cast(attrs, [:data])
  #   |> validate_required([:data])
  # end
end
