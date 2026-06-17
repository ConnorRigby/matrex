defmodule Matrex.DeviceOneTimeKey do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, [autogenerate: true]}
  schema "device_one_time_keys" do
    field :name, :string
    field :key, :string
    field :signatures, :map

    belongs_to :device, Matrex.Device,
      foreign_key: :device_id,
      type: :string,
      references: :device_id

    belongs_to :user, Matrex.User,
      foreign_key: :user_id,
      type: :string,
      references: :user_id

    timestamps()
  end

  def changeset(one_time_key, attrs \\ %{}) do
    one_time_key
    |> cast(attrs, [:name, :key, :signatures, :device_id, :user_id])
    |> validate_required([:name, :key, :signatures])
  end
end
