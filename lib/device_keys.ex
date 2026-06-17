defmodule Matrex.DeviceKeys do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  schema "device_keys" do
    field :keys, :map
    field :algorithms, {:array, :string}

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

  def changeset(device_keys, attrs \\ %{}) do
    device_keys
    |> cast(attrs, [:keys, :algorithms, :device_id, :user_id])
    |> validate_required([:keys, :algorithms, :device_id, :user_id])
  end
end
