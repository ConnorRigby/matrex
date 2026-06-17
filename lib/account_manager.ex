defmodule Matrex.AccountManager do
  use GenServer
  require Logger
  # import Ecto.Query

  def login(session) do
    GenServer.call(__MODULE__, {:login, session})
  end

  def get_identity_keys() do
    GenServer.call(__MODULE__, :get_identity_keys)
  end

  def generate_one_time_keys(count) do
    GenServer.call(__MODULE__, {:generate_one_time_keys, count})
  end

  def mark_keys_as_published() do
    GenServer.call(__MODULE__, :mark_keys_as_published)
  end

  def create_olm_session(device_one_time_key) do
    GenServer.call(__MODULE__, {:create_olm_session, device_one_time_key})
  end

  def encrypt_olm_message(olm_session, plaintext) do
    GenServer.call(__MODULE__, {:encrypt_olm_message, olm_session, plaintext})
  end

  def handle_olm_message(content) do
    GenServer.call(__MODULE__, {:handle_olm_message, content})
  end

  def create_outbound_megolm_session() do
    GenServer.call(__MODULE__, :create_outbound_megolm_session)
  end

  def handle_megolm_message(event) do
    GenServer.call(__MODULE__, {:handle_megolm_message, event})
  end

  def start_link(args) do
    GenServer.start_link(__MODULE__, args, name: __MODULE__)
  end

  def init(_) do
    {:ok, %{account: nil}, {:continue, :init_account}}
  end

  def handle_continue(:init_account, state) do
    account_result =
      case Matrex.Repo.one(Matrex.Account) do
        nil ->
          create_account()

        account ->
          unpickle_account(account)
      end

    {:noreply, %{state | account: account_result}}
  end

  def handle_call(call, _from, %{account: nil} = state) do
    Logger.warning("Unhandled call: #{inspect(call)}")
    {:noreply, state}
  end

  def handle_call({:login, session}, _from, state) do
    changeset =
      Matrex.Account.changeset(state.account, %{
        device_id: session.device_id,
        user_id: session.user_id
      })

    account = Matrex.Repo.update!(changeset)
    {:reply, :ok, %{state | account: account}}
  end

  def handle_call(:get_identity_keys, _from, state) do
    identity_keys = Vodozemac.identity_keys(state.account.account)

    payload = %{
      user_id: state.account.user_id,
      device_id: state.account.device_id,
      algorithms: [
        "m.olm.v1.curve25519-aes-sha2",
        "m.megolm.v1.aes-sha2"
      ],
      keys: %{
        "curve25519:#{state.account.device_id}" => identity_keys.curve25519,
        "ed25519:#{state.account.device_id}" => identity_keys.ed25519
      }
    }

    signature = Vodozemac.sign(state.account.account, Jcs.encode(payload))

    signed_payload =
      Map.put(payload, :signatures, %{
        state.account.user_id => %{"ed25519:#{state.account.device_id}" => signature}
      })

    {:reply, %{device_keys: signed_payload}, state}
  end

  def handle_call({:generate_one_time_keys, count}, _from, state) do
    %{created: created, removed: removed} =
      Vodozemac.generate_one_time_keys(state.account.account, count)

    if removed != [] do
      Logger.warning("Removed keys: #{inspect(removed)}")
    end

    one_time_keys =
      Enum.into(created, %{}, fn created_key ->
        key_id = "signed_curve25519:#{Ecto.UUID.generate()}"
        object = %{"key" => created_key}
        signature = Vodozemac.sign(state.account.account, Jcs.encode(object))

        signed_payload =
          Map.put(object, :signatures, %{
            state.account.user_id => %{"ed25519:#{state.account.device_id}" => signature}
          })

        {key_id, signed_payload}
      end)

    {:reply, %{one_time_keys: one_time_keys}, state}
  end

  def handle_call(:mark_keys_as_published, _, state) do
    :ok = Vodozemac.mark_keys_as_published(state.account.account)
    {:reply, :ok, %{state | account: pickle_account(state.account)}}
  end

  def handle_call({:create_olm_session, one_time_key}, _, state) do
    if device_keys = find_device_keys(one_time_key) do
      olm_session = create_outbound_session(state, device_keys, one_time_key)
      {:reply, {:ok, olm_session.session_id}, state}
    else
      {:reply, {:error, :no_keys_for_device}, state}
    end
  end

  def handle_call({:encrypt_olm_message, olm_session_id, plaintext}, _, state) do
    if olm_session = find_olm_session(olm_session_id) do
      {type, message} = Vodozemac.encrypt(olm_session.session, plaintext)
      pickle_session(olm_session)
      {:reply, {:ok, type, message}, state}
    else
      {:reply, {:error, :no_session}, state}
    end
  end

  def handle_call({:handle_olm_message, content}, _, state) do
    handled =
      Enum.map(content.ciphertext, fn {reciever_key_id, message} ->
        case message.type do
          0 -> handle_olm_prekey(reciever_key_id, content, message, state)
          1 -> handle_olm_normal(reciever_key_id, content, message, state)
        end
      end)

    case handled do
      [result] ->
        result

      unhandled ->
        Logger.error("Unhandled events: #{inspect(unhandled)}")
        {:reply, {:error, :unknown}, state}
    end
  end

  def handle_call(:create_outbound_megolm_session, _, state) do
    {:reply, {:error, :not_implemented}, state}
  end

  def handle_call({:handle_megolm_message, event}, _, state) do
    case find_inbound_megolm_session(event.content.session_id) do
      nil ->
        megolm_session =
          create_inbound_megolm_session(event.sender, event.content)

        {:reply, {:ok, megolm_session.session_id}, state}

      megolm_session ->
        {:reply, {:ok, megolm_session.session_id}, state}
    end
  end

  def handle_olm_prekey(reciever_key_id, content, message, state) do
    identity_keys = Vodozemac.identity_keys(state.account.account)
    device_id = state.account.device_id
    user_id = state.account.user_id

    if reciever_key_id == identity_keys.curve25519 do
      if device_keys = find_device_keys(%{device_id: device_id, user_id: user_id}) do
        case create_inbound_session(state, device_keys, content, message) do
          {:ok, plaintext, _session} ->
            {:reply, {:ok, Jason.decode!(plaintext)}, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
      else
        {:reply, {:error, :no_keys_for_device}, state}
      end
    else
      {:reply, {:error, :unknown_receiver}, state}
    end
  end

  def handle_olm_normal(_reciever_key_id, _content, _message, state) do
    {:reply, {:error, :not_implemented}, state}
  end

  defp create_account() do
    account = Vodozemac.create_account()
    Matrex.Repo.insert!(%Matrex.Account{pickle: Vodozemac.pickle(account)})
    %{Matrex.Repo.one!(Matrex.Account) | account: account}
  end

  defp unpickle_account(account) do
    %{account | account: Vodozemac.unpickle(account.pickle)}
  end

  defp pickle_account(account) do
    updated =
      Ecto.Changeset.change(account, pickle: Vodozemac.pickle(account.account))
      |> Matrex.Repo.update!()

    %{Matrex.Repo.one!(Matrex.Account) | account: updated.account}
  end

  defp create_outbound_session(state, device_keys, one_time_key) do
    recipient_curve25519 = device_keys.keys["curve25519:#{one_time_key.device_id}"]

    session =
      Vodozemac.create_outbound_session(
        state.account.account,
        recipient_curve25519,
        one_time_key.key
      )

    session_id = Vodozemac.session_id(session)

    session_pickle = Vodozemac.pickle_session(session)

    changeset =
      Matrex.OLMSession.changeset(%Matrex.OLMSession{session_id: session_id}, %{
        device_id: one_time_key.device_id,
        user_id: one_time_key.user_id,
        pickle: session_pickle
      })

    %{Matrex.Repo.insert!(changeset) | session: session}
  end

  defp create_inbound_session(state, device_keys, content, message) do
    case Vodozemac.create_inbound_session(state.account.account, content.sender_key, message.body) do
      {:error, reason} ->
        {:error, reason}

      {plaintext, session} ->
        session_id = Vodozemac.session_id(session)

        session_pickle = Vodozemac.pickle_session(session)

        changeset =
          Matrex.OLMSession.changeset(%Matrex.OLMSession{session_id: session_id}, %{
            device_id: device_keys.device_id,
            user_id: device_keys.user_id,
            pickle: session_pickle
          })

        {:ok, plaintext, %{Matrex.Repo.insert!(changeset) | session: session}}
    end
  end

  defp pickle_session(olm_session) do
    session_pickle = Vodozemac.pickle_session(olm_session.session)
    changeset = Matrex.OLMSession.changeset(olm_session, %{pickle: session_pickle})
    Matrex.Repo.update!(changeset)
  end

  defp find_device_keys(%{device_id: device_id, user_id: user_id})
       when is_nil(device_id) or is_nil(user_id) do
    nil
  end

  defp find_device_keys(%{device_id: device_id, user_id: user_id}) do
    Matrex.Repo.get_by(Matrex.DeviceKeys, device_id: device_id, user_id: user_id)
  end

  defp find_olm_session(session_id) do
    case Matrex.Repo.get_by(Matrex.OLMSession, session_id: session_id) do
      nil ->
        nil

      olm_session ->
        session = Vodozemac.unpickle_session(olm_session.pickle)
        %{olm_session | session: session}
    end
  end

  defp find_inbound_megolm_session(megolm_session_id) do
    case Matrex.Repo.get_by(Matrex.MegOLMSession, session_id: megolm_session_id) do
      nil ->
        nil

      megolm_session ->
        session = Vodozemac.unpickle_inbound_group_session(megolm_session.pickle)
        %{megolm_session | session: session}
    end
  end

  defp create_inbound_megolm_session(sender_id, %{
         room_id: room_id,
         session_id: session_id,
         session_key: session_key
       }) do
    session = Vodozemac.create_inbound_group_session(session_key)
    pickle = Vodozemac.pickle_inbound_group_session(session)

    changeset =
      Matrex.MegOLMSession.changeset(%Matrex.MegOLMSession{session_id: session_id}, %{
        pickle: pickle,
        user_id: sender_id,
        room_id: room_id,
        session_key: session_key
      })

    %{Matrex.Repo.insert!(changeset) | session: session}
  end
end
