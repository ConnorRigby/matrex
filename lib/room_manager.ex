defmodule Matrex.RoomManager do
  def sync_room_join(room_id, room) do
    case Matrex.Room.whereis(room_id) do
      nil ->
        {:ok, _pid} = Matrex.RoomSupervisor.start_room(room_id)
        :ok

      _ ->
        :ok
    end

    Matrex.Room.sync_room_join(room_id, room)
  end
end
