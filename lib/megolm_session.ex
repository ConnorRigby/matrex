defmodule Matrex.MegOLMSession do
  use Ecto.Schema
  import Ecto.Changeset

  @derive {Inspect, [except: [:pickle, :pickle_data]]}

  @primary_key {:session_id, :string, []}
  schema "megolm_sessions" do
    field :session, :map, virtual: true
    field :session_key, :string
    field :room_id, :string

    belongs_to :user, Matrex.User,
      foreign_key: :user_id,
      type: :string,
      references: :user_id

    field :pickle, :binary
    field :pickle_data, :map, source: :pickle
    timestamps()
  end

  def changeset(megolm_session, attrs \\ %{}) do
    megolm_session
    |> cast(attrs, [:session_id, :session_key, :room_id, :user_id, :pickle])
    |> validate_required([:session_id, :session_key, :room_id, :user_id, :pickle])
  end
end
