defmodule Matrex.Device do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:device_id, :string, autogenerate: false}
  schema "devices" do
    belongs_to :user, Matrex.User, type: :string, source: :user_id, references: :user_id
    has_many :device_keys, Matrex.DeviceKeys, foreign_key: :device_id
    has_many :device_one_time_keys, Matrex.DeviceOneTimeKey, foreign_key: :device_id
    has_many :olm_sessions, Matrex.OLMSession, foreign_key: :device_id
    timestamps()
  end

  def changeset(device, attrs \\ %{}) do
    device
    |> cast(attrs, [:device_id, :user_id])
    |> validate_required([:device_id, :user_id])
  end
end
