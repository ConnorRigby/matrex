defmodule Matrex.API.Sync.Rooms do
  alias Matrex.API.Sync.Rooms.Room
  defstruct [:join]

  def from_response(%{"join" => join}) do
    join =
      Map.new(join, fn {room_id, room} ->
        {room_id, Room.from_response(room)}
      end)

    %__MODULE__{join: join}
  end
end
