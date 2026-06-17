defmodule Matrex.Devices do
  import Ecto.Query
  alias Ecto.Multi
  alias Matrex.Device
  alias Matrex.Repo
  alias Matrex.DeviceKeys
  alias Matrex.DeviceOneTimeKey

  def get_device_ids_for_user(user_id) do
    Repo.all(from u in Device, where: u.user_id == ^user_id, select: u.device_id)
  end

  def save_device_keys(device_keys) do
    result =
      device_keys
      |> Enum.reduce(Multi.new(), fn {user_id, device_keys}, multi ->
        Enum.reduce(device_keys, multi, fn {device_id, device_keys}, multi ->
          multi =
            Multi.run(multi, {:device, device_id}, fn repo, _changes ->
              if device = repo.get_by(Device, device_id: device_id) do
                {:ok, device}
              else
                changeset =
                  Device.changeset(%Device{device_id: device_id, user_id: user_id}, %{
                    device_id: device_id,
                    user_id: user_id
                  })

                repo.insert(changeset)
              end
            end)

          Multi.run(multi, {:device_keys, device_id}, fn repo, _changes ->
            case repo.get_by(DeviceKeys, device_id: device_id, user_id: user_id) do
              nil ->
                changeset = DeviceKeys.changeset(%DeviceKeys{user_id: user_id}, device_keys)
                repo.insert(changeset)

              existing ->
                {:ok, existing}
            end
          end)
        end)
      end)
      |> Repo.transact()

    case result do
      {:ok, _} -> :ok
      {:error, _step, reason, _} -> {:error, reason}
    end
  end

  def save_device_one_time_keys(one_time_keys) do
    result =
      one_time_keys
      |> Enum.reduce(Multi.new(), fn {user_id, one_time_keys}, multi ->
        Enum.reduce(one_time_keys, multi, fn {device_id, one_time_keys}, multi ->
          Enum.reduce(one_time_keys, multi, fn {key_name, one_time_key}, multi ->
            key_id = device_id <> "." <> user_id <> "." <> key_name

            changeset =
              DeviceOneTimeKey.changeset(
                %DeviceOneTimeKey{
                  name: key_name,
                  device_id: device_id,
                  user_id: user_id
                },
                one_time_key
              )

            Multi.insert(multi, {:one_time_key, key_id}, changeset)
          end)
        end)
      end)
      |> Repo.transact()

    case result do
      {:ok, _} -> :ok
      {:error, _step, reason, _} -> {:error, reason}
    end
  end
end
