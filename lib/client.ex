defmodule Matrex.Client do
  use GenServer
  require Logger

  alias Matrex.API
  alias Matrex.AccountManager
  alias Matrex.Devices
  alias Matrex.DeviceManager
  alias Matrex.Session
  alias Matrex.Repo
  alias Matrex.RoomManager

  def query_keys(members) do
    GenServer.cast(__MODULE__, {:query_keys, members})
  end

  def claim_keys(members) do
    GenServer.cast(__MODULE__, {:claim_otks, members})
  end

  def start_link(args, opts \\ [name: __MODULE__]) do
    GenServer.start_link(__MODULE__, args, opts)
  end

  def init(args) do
    username = args[:username]
    password = args[:password]
    state = %{session: nil, one_time_key_counts: nil, sync: nil}

    cond do
      is_nil(username) or is_nil(password) ->
        {:error, :missing_credentials, state}

      true ->
        events = [:load_session, {:login, username, password}, :sync]
        {:ok, state, {:continue, events}}
    end
  end

  def handle_continue([:load_session | next], state) do
    session =
      case Repo.one(Session) do
        nil -> create_session()
        session -> load_session(session)
      end

    {:noreply, %{state | session: session}, {:continue, next}}
  end

  # First Login: upload_keys and generate_and_upload_otks before continuing
  def handle_continue(
        [{:login, username, password} | next],
        %{session: %{access_token: nil}} = state
      ) do
    case API.login_password(
           state.session,
           %{type: "m.id.user", user: username},
           password
         ) do
      {:ok, login} ->
        Logger.info("Login ok: #{inspect(login)}")
        changeset = Session.changeset(state.session, login)
        session = Repo.update!(changeset)
        AccountManager.login(session)

        {:noreply, %{state | session: session},
         {:continue, [:upload_identity_keys, :generate_and_upload_otks] ++ next}}

      {:error, reason} ->
        Logger.error("Login error: #{inspect(reason)}")
        {:stop, {:error, reason}, %{state | session: nil}}
    end
  end

  # Login when already have an access token.
  #   upload_keys already done on first login
  #   TODO: create a check, then: generate_and_upload_otks
  def handle_continue([{:login, _username, _password} | next], state) do
    case API.whoami(state.session) do
      {:ok, login} ->
        Logger.info("Whoami ok: #{inspect(login)}")
        changeset = Session.changeset(state.session, login)
        {:noreply, %{state | session: Repo.update!(changeset)}, {:continue, next}}

      {:error, reason} ->
        changeset =
          Session.changeset(state.session, %{
            access_token: nil,
            home_server: nil,
            user_id: nil
          })

        session = Repo.update!(changeset)
        Logger.error("Whoami error: #{inspect(reason)}")
        {:stop, {:error, reason}, %{state | session: session}}
    end
  end

  def handle_continue([:sync | next], state) do
    sync = spawn_monitor(fn -> sync_process(__MODULE__, state.session) end)
    {:noreply, %{state | sync: sync}, {:continue, next}}
  end

  def handle_continue([{:sync_account_data, []} | next], state) do
    {:noreply, state, {:continue, next}}
  end

  def handle_continue([{:sync_account_data, [_event | rest]} | next], state) do
    {:noreply, state, {:continue, [{:sync_account_data, rest} | next]}}
  end

  def handle_continue([{:sync_presence, []} | next], state) do
    {:noreply, state, {:continue, next}}
  end

  def handle_continue([{:sync_presence, [_event | rest]} | next], state) do
    {:noreply, state, {:continue, [{:sync_presence, rest} | next]}}
  end

  def handle_continue([{:sync_to_device, []} | next], state) do
    {:noreply, state, {:continue, next}}
  end

  def handle_continue([{:sync_to_device, [event | rest]} | next], state) do
    DeviceManager.sync_to_device(event)
    {:noreply, state, {:continue, [{:sync_to_device, rest} | next]}}
  end

  def handle_continue([{:sync_rooms, rooms} | next], state) do
    events = [{:sync_room_join, Enum.to_list(rooms.join)}]
    {:noreply, state, {:continue, events ++ next}}
  end

  def handle_continue([{:sync_room_join, []} | next], state) do
    {:noreply, state, {:continue, next}}
  end

  def handle_continue([{:sync_room_join, [{room_id, room} | rest]} | next], state) do
    :ok = RoomManager.sync_room_join(room_id, room)
    {:noreply, state, {:continue, [{:sync_room_join, rest}] ++ next}}
  end

  def handle_continue([:generate_and_upload_otks | next], state) do
    one_time_keys = Matrex.AccountManager.generate_one_time_keys(10)

    case Matrex.API.upload_keys(state.session, one_time_keys) do
      {:ok, %{one_time_key_counts: one_time_key_counts}} ->
        :ok = AccountManager.mark_keys_as_published()
        Logger.info("upload_keys ok: #{Enum.count(one_time_keys.one_time_keys)}")
        {:noreply, %{state | one_time_key_counts: one_time_key_counts}, {:continue, next}}

      {:error, reason} ->
        Logger.error("upload_keys error: #{inspect(reason)}")
        {:stop, {:error, reason}, %{state | one_time_key_counts: nil}}
    end
  end

  def handle_continue([:upload_identity_keys | next], state) do
    keys = AccountManager.get_identity_keys()

    case API.upload_keys(state.session, keys) do
      {:ok, %{one_time_key_counts: one_time_key_counts}} ->
        Logger.info("upload_keys ok: #{inspect(one_time_key_counts)}")
        {:noreply, %{state | one_time_key_counts: one_time_key_counts}, {:continue, next}}

      {:error, reason} ->
        Logger.error("upload_keys error: #{inspect(reason)}")
        {:stop, {:error, reason}, %{state | one_time_key_counts: nil}}
    end
  end

  def handle_continue([{:query_keys, members} | next], state) do
    query = Map.new(members, fn member_id -> {member_id, []} end)

    case API.keys_query(state.session, %{device_keys: query}) do
      {:ok, response} ->
        :ok = Devices.save_device_keys(response.device_keys)
        Logger.info("query_keys ok")
        {:noreply, state, {:continue, next}}

      {:error, reason} ->
        Logger.error("query_keys error: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  def handle_continue([{:claim_otks, members} | next], state) do
    one_time_keys =
      Map.new(members, fn member_id ->
        devices = Devices.get_device_ids_for_user(member_id)
        {member_id, Map.new(devices, fn device_id -> {device_id, "signed_curve25519"} end)}
      end)

    case Matrex.API.claim_keys(state.session, %{one_time_keys: one_time_keys}) do
      {:ok, response} ->
        :ok = Devices.save_device_one_time_keys(response.one_time_keys)
        Logger.info("claim_keys ok")
        {:noreply, state, {:continue, next}}

      {:error, reason} ->
        Logger.error("query_keys error: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  # no more tasks
  def handle_continue([], state) do
    Logger.info("sync ok")
    {:noreply, state, :hibernate}
  end

  def handle_cast({:query_keys, members}, state) do
    {:noreply, state, {:continue, [{:query_keys, members}]}}
  end

  def handle_cast({:claim_otks, members}, state) do
    {:noreply, state, {:continue, [{:claim_otks, members}]}}
  end

  def handle_info(%API.Sync{} = sync, state) do
    account_data =
      if sync.account_data, do: [{:sync_account_data, sync.account_data.events}], else: []

    presence = if sync.presence, do: [{:sync_presence, sync.presence.events}], else: []
    rooms = if sync.rooms, do: [{:sync_rooms, sync.rooms}], else: []
    to_device = if sync.to_device, do: [{:sync_to_device, sync.to_device.events}], else: []

    events = account_data ++ presence ++ rooms ++ to_device

    if length(events) > 0 do
      {:noreply, %{state | one_time_key_counts: sync.device_one_time_keys_count},
       {:continue, events}}
    else
      Logger.info("sync ok")
      {:noreply, %{state | one_time_key_counts: sync.device_one_time_keys_count}, :hibernate}
    end
  end

  # sync process exited
  def handle_info({:DOWN, mon, :process, pid, :normal}, %{sync: {pid, mon}} = state) do
    {:noreply, %{state | sync: nil}, :hibernate}
  end

  def handle_info({:DOWN, mon, :process, pid, reason}, %{sync: {pid, mon}} = state) do
    Logger.error("sync error")
    {:stop, reason, %{state | sync: nil}}
  end

  defp create_session() do
    Repo.insert!(%Session{home_server_uri: URI.parse("http://localhost:8008")})
  end

  defp load_session(device) do
    device
  end

  defp sync_process(parent, device, query \\ nil) do
    case API.sync(device, query) do
      {:ok, sync} ->
        send(parent, sync)

        sync_process(parent, device, %{since: sync.next_batch, timeout: :timer.seconds(30)})

      error ->
        error
    end
  end
end
