defmodule Matrex.Account do
  use Ecto.Schema
  import Ecto.Changeset

  @derive {Inspect, [except: [:pickle, :pickle_data]]}
  # @primary_key {:id, :binary_id, autogenerate: true}
  schema "account" do
    field :account, :map, virtual: true
    field :pickle, :binary
    field :pickle_data, :map, source: :pickle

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

  @type t :: %__MODULE__{}

  def changeset(account, attrs \\ %{}) do
    account
    |> cast(attrs, [:device_id, :user_id])
    |> validate_required([:device_id, :user_id])
  end
end
