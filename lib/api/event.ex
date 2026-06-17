defmodule Matrex.API.Event do
  @event_modules %{
    "m.room.member" => Matrex.API.Event.RoomMember,
    "m.room.encryption" => Matrex.API.Event.RoomEncryption,
    "m.room.encrypted" => Matrex.API.Event.RoomEncrypted,
    "m.room_key" => Matrex.API.Event.RoomKey,
    "m.room.message" => Matrex.API.Event.RoomMessage
  }

  defstruct [
    :type,
    :event_id,
    :sender,
    :state_key,
    :origin_server_ts,
    :content,
    :unsigned
  ]

  def from_response(%{"type" => type} = event) do
    %__MODULE__{
      type: type,
      event_id: event["event_id"],
      sender: event["sender"],
      state_key: event["state_key"],
      origin_server_ts: event["origin_server_ts"],
      content: content_from_response(type, event["content"]),
      unsigned: unsigned_from_response(type, event["unsigned"])
    }
  end

  defp content_from_response(type, content) do
    case module_for_type(type) do
      nil -> content
      module -> module.from_response(content)
    end
  end

  def unsigned_from_response(_, nil), do: nil

  def unsigned_from_response(type, unsigned) do
    Map.new(unsigned, fn
      {"age", age} ->
        {:age, age}

      {"transaction_id", transaction_id} ->
        {:transaction_id, transaction_id}

      {"replaces_state", replaces_state} ->
        {:replaces_state, replaces_state}

      {"redacted_by", redacted_by} ->
        {:redacted_by, redacted_by}

      {"redacted_because", redacted_because} ->
        {:redacted_because, from_response(redacted_because)}

      {"prev_content", prev_content} ->
        case module_for_type(type) do
          nil -> {:prev_content, prev_content}
          module -> {:prev_content, module.from_response(prev_content)}
        end

      other ->
        other
    end)
  end

  def module_for_type(type), do: @event_modules[type]

  defimpl Inspect do
    def inspect(event, opts) do
      case Matrex.API.Event.module_for_type(event.type) do
        nil -> "#Event<#{event.type}>"
        _ -> Inspect.Any.inspect(event, opts)
      end
    end
  end
end
