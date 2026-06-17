defmodule Matrex.User do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:user_id, :string, []}
  schema "users" do
    has_many :devices, Matrex.Device, references: :user_id, foreign_key: :user_id
    has_many :device_keys, Matrex.DeviceKeys, references: :user_id, foreign_key: :user_id
    has_many :device_one_time_keys, Matrex.DeviceOneTimeKey, foreign_key: :device_id
    has_many :olm_sessions, Matrex.OLMSession, foreign_key: :device_id
    timestamps()
  end

  def changeset(user, attrs \\ %{}) do
    user
    |> cast(attrs, [:user_id])
    |> validate_required([:user_id])
  end
end
