defmodule Matrex.Session do
  use Ecto.Schema
  import Ecto.Changeset

  defmodule HomeServerUri do
    @behaviour Ecto.Type

    def type, do: :string

    # Cast external values into the Ecto type
    def cast(%URI{} = uri), do: {:ok, uri}

    def cast(uri) when is_binary(uri) do
      {:ok, URI.parse(uri)}
    rescue
      _ -> :error
    end

    def cast(_), do: :error

    # Load from database
    def load(uri) when is_binary(uri) do
      {:ok, URI.parse(uri)}
    end

    def load(_), do: :error

    # Dump to database
    def dump(%URI{} = uri) do
      {:ok, URI.to_string(uri)}
    end

    def dump(uri) when is_binary(uri) do
      {:ok, uri}
    end

    def dump(_), do: :error

    # Optional: allows Ecto to compare values correctly
    def equal?(%URI{} = a, %URI{} = b) do
      URI.to_string(a) == URI.to_string(b)
    end

    def equal?(a, b), do: a == b

    def embed_as(_format), do: :dump
    def format(_), do: "URI"
  end

  @type t :: %__MODULE__{
          home_server_uri: URI.t(),
          access_token: nil | String.t(),
          home_server: nil | String.t(),
          user_id: nil | String.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:device_id, :binary_id, autogenerate: true}

  @derive {Inspect, except: [:access_token, :home_server_uri]}
  schema "session" do
    field :home_server_uri, HomeServerUri
    field :access_token, :string
    field :home_server, :string
    field :user_id, :string
    timestamps()
  end

  def changeset(session, attrs \\ %{}) do
    session
    |> cast(attrs, [:access_token, :home_server, :user_id])
  end
end
