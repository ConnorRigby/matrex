defmodule Matrex.API do
  @behaviour Matrex.APIBehaviour
  @impl Matrex.APIBehaviour

  def login_password(session, identifier, password) do
    payload = %{
      type: "m.login.password",
      identifier: identifier,
      password: password,
      device_id: session.device_id,
      display_name: Application.get_env(:matrex, Matrex.Repo)[:database]
    }

    case Req.post(url(session, ["_matrix", "client", "v3", "login"]), json: payload) do
      {:ok, %{status: 200, body: body}} ->
        login_ok(body)

      {:ok, %{status: 403, body: body}} ->
        {:error, Matrex.APIError.from_json(body)}

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  defp login_ok(%{
         "access_token" => access_token,
         "device_id" => device_id,
         "home_server" => home_server,
         "user_id" => user_id
       }) do
    {:ok,
     %{
       access_token: access_token,
       device_id: device_id,
       home_server: home_server,
       user_id: user_id
     }}
  end

  def whoami(session) do
    case Req.get(url(session, ["_matrix", "client", "v3", "account", "whoami"]),
           headers: headers(session)
         ) do
      {:ok, %{status: 200, body: %{"user_id" => user_id, "device_id" => device_id}}} ->
        {:ok, %{user_id: user_id, device_id: device_id}}

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  @impl Matrex.APIBehaviour
  def join_room(session, room_id) do
    case Req.post(url(session, ["_matrix", "client", "v3", "rooms", room_id, "join"]),
           headers: headers(session)
         ) do
      {:ok, %{status: 200}} ->
        :ok

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  @impl Matrex.APIBehaviour
  def leave_room(session, room_id) do
    case Req.post(url(session, ["_matrix", "client", "v3", "rooms", room_id, "leave"]),
           headers: headers(session)
         ) do
      {:ok, %{status: 200}} ->
        :ok

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  @impl Matrex.APIBehaviour
  def send_room_message(session, room_id, transaction_id, message) do
    case Req.put(
           url(session, [
             "_matrix",
             "client",
             "v3",
             "rooms",
             room_id,
             "send",
             "m.room.message",
             transaction_id
           ]),
           headers: headers(session),
           json: message
         ) do
      {:ok, %{status: 200, body: %{"event_id" => event_id}}} ->
        {:ok, %{event_id: event_id}}

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  def send_to_device(session, transaction_id, message) do
    case Req.put(
           url(session, [
             "_matrix",
             "client",
             "v3",
             "sendToDevice",
             "m.room.encrypted",
             transaction_id
           ]),
           headers: headers(session),
           json: message
         ) do
      {:ok, %{status: 200, body: response}} ->
        {:ok, response}

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  def upload_keys(session, keys) do
    case Req.post(
           url(session, [
             "_matrix",
             "client",
             "v3",
             "keys",
             "upload"
           ]),
           headers: headers(session),
           json: keys
         ) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Matrex.API.OneTimeKeyCounts.from_response(body)}

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  def keys_query(session, query) do
    case Req.post(
           url(session, [
             "_matrix",
             "client",
             "v3",
             "keys",
             "query"
           ]),
           headers: headers(session),
           json: query
         ) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Matrex.API.DeviceKeys.from_response(body)}

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  def claim_keys(session, claim) do
    case Req.post(
           url(session, [
             "_matrix",
             "client",
             "v3",
             "keys",
             "claim"
           ]),
           headers: headers(session),
           json: claim
         ) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Matrex.API.ClaimKeys.from_response(body)}

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  def devices(session) do
    case Req.get(
           url(session, [
             "_matrix",
             "client",
             "v3",
             "devices"
           ]),
           headers: headers(session)
         ) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Matrex.API.Devices.from_response(body)}

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  def delete_devices(session, payload, identifier, password) do
    case Req.post(
           url(session, [
             "_matrix",
             "client",
             "v3",
             "delete_devices"
           ]),
           headers: headers(session),
           json: payload
         ) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 401, body: %{"session" => session_challenge}}} ->
        new_payload =
          Map.merge(payload, %{
            auth: %{
              type: "m.login.password",
              identifier: identifier,
              password: password,
              session: session_challenge
            }
          })

        delete_devices(session, new_payload, identifier, password)

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  def sync(session, query \\ nil) do
    case Req.get(
           url(
             session,
             [
               "_matrix",
               "client",
               "v3",
               "sync"
             ],
             query
           ),
           headers: headers(session),
           receive_timeout: sync_timeout(query[:timeout])
         ) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Matrex.API.Sync.from_response(body)}

      {:ok, %{body: body}} ->
        {:error, Matrex.APIError.from_json(body)}
    end
  end

  defp sync_timeout(nil), do: :timer.seconds(5)
  defp sync_timeout(timeout), do: timeout + :timer.seconds(5)

  defp url(session, path, query \\ nil) do
    base = %{session.home_server_uri | path: "/" <> Enum.join(path, "/")}

    if query do
      %{base | query: URI.encode_query(query)}
    else
      base
    end
  end

  defp headers(session) do
    [{"Authorization", "Bearer " <> session.access_token}]
  end
end
