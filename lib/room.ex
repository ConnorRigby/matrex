defmodule Matrex.Room do
  use GenServer
  require Logger

  def sync_room_join(room_id, room) do
    GenServer.cast(via(room_id), {:sync_room_join, room})
  end

  def start_link(opts) do
    room_id = Keyword.fetch!(opts, :room_id)

    GenServer.start_link(
      __MODULE__,
      room_id,
      name: via(room_id)
    )
  end

  def whereis(room_id) do
    case Registry.lookup(Matrex.RoomRegistry, room_id) do
      [{pid, _}] -> pid
      [] -> nil
    end
  end

  def via(room_id) do
    {:via, Registry, {Matrex.RoomRegistry, room_id}}
  end

  def init(room_id) do
    {:ok, %{room_id: room_id, members: %{}, encryption: false}, :hibernate}
  end

  def handle_cast({:sync_room_join, room}, state) do
    events = [{:sync_room_state, room.state.events}, {:sync_room_timeline, room.timeline.events}]
    {:noreply, state, {:continue, events}}
  end

  def handle_continue([], state) do
    {:noreply, state, :hibernate}
  end

  def handle_continue([{:sync_room_state, []} | next], state) do
    {:noreply, state, {:continue, next}}
  end

  def handle_continue([{:sync_room_state, [event | rest]} | next], state) do
    state = sync_room_state(state, event)
    {:noreply, state, {:continue, [{:sync_room_state, rest}] ++ next}}
  end

  def handle_continue([{:sync_room_timeline, []} | next], state) do
    {:noreply, state, {:continue, next}}
  end

  def handle_continue([{:sync_room_timeline, [event | rest]} | next], state) do
    state = sync_room_timeline(state, event)
    {:noreply, state, {:continue, [{:sync_room_timeline, rest}] ++ next}}
  end

  defp sync_room_state(state, %{type: "m.room.member"} = event) do
    members = Map.put(state.members, event.state_key, event.content)

    attrs = %{
      avatar_url: event.content.avatar_url,
      displayname: event.content.displayname,
      membership: event.content.membership
    }

    _ = Matrex.Users.create_or_update_user(event.state_key, attrs)
    %{state | members: members}
  end

  defp sync_room_state(state, %{type: "m.room.encryption"} = event) do
    %{state | encryption: event.content}
  end

  defp sync_room_state(state, _event), do: state

  defp sync_room_timeline(state, %{type: "m.room.encrypted"} = event) do
    case event.content do
      %{algorithm: "m.megolm.v1.aes-sha2"} = content ->
        case Matrex.Repo.get_by(Matrex.MegOLMSession, session_id: content.session_id) do
          nil ->
            Logger.error("No session for message: #{inspect(event)}")
            state

          megolm_session ->
            session = Vodozemac.unpickle_inbound_group_session(megolm_session.pickle)

            case Vodozemac.decrypt_inbound_group_session_message(session, content.ciphertext) do
              %{plaintext: plaintext} ->
                pickle = Vodozemac.pickle_inbound_group_session(session)
                Matrex.Repo.update!(Ecto.Changeset.change(megolm_session, pickle: pickle))
                response = Jason.decode!(plaintext)
                handle_room_event(state, Matrex.API.Event.from_response(response))

              error ->
                Logger.error("Failed to decrypt megolm message: #{inspect(error)}")
                state
            end
        end

      unhandled ->
        Logger.error("Unhandled encrypted event: #{inspect(unhandled)}")
        state
    end
  end

  defp sync_room_timeline(state, _event), do: state

  defp handle_room_event(state, event) do
    Logger.warning("Unhandled room event: #{inspect(event)}")
    state
  end
end
