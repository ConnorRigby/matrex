defmodule Matrex.DeviceManager do
  require Logger
  alias Matrex.AccountManager
  alias Matrex.API.Event
  alias Matrex.API.Event.RoomEncrypted

  def sync_to_device(%Event{type: "m.room.encrypted"} = event) do
    IO.inspect(event, label: "event")

    case event.content do
      %RoomEncrypted{algorithm: "m.olm.v1.curve25519-aes-sha2", ciphertext: %{}} = content ->
        case AccountManager.handle_olm_message(content) do
          {:ok, payload} ->
            case Matrex.API.Event.from_response(payload) do
              %{type: "m.room_key", content: %{algorithm: "m.megolm.v1.aes-sha2"}} = event ->
                case AccountManager.handle_megolm_message(event) do
                  {:ok, result} ->
                    Logger.info("handle_megolm_message: #{inspect(result)}")

                  error ->
                    Logger.error("Failed to handle megolm: #{inspect(error)}")
                end

              unhandled ->
                Logger.info("unhandled olm message: #{inspect(unhandled)}")
            end

          error ->
            Logger.error("Failed to decrypt message: #{inspect(error)}")
        end

        :ok

      encrypted ->
        Logger.error("unhandled m.room.encrypted message: #{inspect(encrypted)}")
    end
  end

  def sync_to_device(event) do
    Logger.info("Unhandled event: #{inspect(event)}")
  end
end
