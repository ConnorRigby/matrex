defmodule Matrex.APIBehaviour do
  @type session :: Matrex.Session.t()

  @type standard_api_error :: {:error, Matrex.APIError.t()}

  @doc """
  Resets and saves an access token to the device

  ```elixir
  iex> {:ok, session} = Matrex.API.login_password(%Matrex.Session{home_server_uri: URI.parse("http://localhost:8008")}, %{type: "m.id.user", user: username}, password)
  {:ok, device_id: "EGHMKVZZCA",
     homeserver: "matrix.pressy4pie.dev",
     user_id: "@username:matrix.pressy4pie.dev"
  >}
  ```
  """
  @callback login_password(session, username :: String.t(), password :: String.t()) ::
              {:ok, session} | standard_api_error()

  @type room_id :: String.t()
  @type transaction_id :: String.t()
  @type message :: %{msgtype: :"m.text", body: String.t()}

  @callback join_room(session, room_id) :: :ok | standard_api_error()
  @callback leave_room(session, room_id) :: :ok | standard_api_error()
  @callback send_room_message(session, room_id, transaction_id, message) ::
              {:ok, %{event_id: String.t()}} | standard_api_error()
end
