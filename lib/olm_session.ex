defmodule Matrex.OLMSession do
  use Ecto.Schema
  import Ecto.Changeset

  @derive {Inspect, [except: [:pickle, :pickle_data]]}

  @primary_key {:session_id, :string, []}
  schema "olm_sessions" do
    field :session, :map, virtual: true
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

  def changeset(olm_session, attrs \\ %{}) do
    olm_session
    |> cast(attrs, [:session_id, :pickle, :device_id, :user_id])
    |> validate_required([:session_id, :device_id, :user_id])
  end
end
