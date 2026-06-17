defmodule Matrex.API.Event.RoomMember do
  defstruct [:avatar_url, :displayname, :membership]

  def from_response(content) do
    %__MODULE__{
      avatar_url: content["avatar_url"],
      displayname: content["displayname"],
      membership: content["membership"]
    }
  end
end
