defmodule ShellHelpers do
  import Ecto.Query
  alias Matrex.Repo
  def get_room_state(room_id) do
    :sys.get_state(Matrex.Room.via(room_id))
  end

  def query_and_claim_otks() do
    Matrex.Client.query_keys(Repo.all(from u in Matrex.User, select: u.user_id))
    Matrex.Client.claim_keys(Repo.all(from u in Matrex.User, select: u.user_id))
  end

  def devices do
    Matrex.API.devices(session())
  end

  def database do
    Application.get_env(:matrex, Matrex.Repo)[:database]
  end

  def username do
    Application.get_env(:matrex, Matrex.Client)[:username]
  end

  def password do
    Application.get_env(:matrex, Matrex.Client)[:password]
  end

  def delete_devices do
    session = session()
    this_device_id = session.device_id
    {:ok, devices} = devices()

    device_ids =
      Enum.reject(devices.devices, fn %{device_id: device_id} ->
        device_id == this_device_id
      end)
      |> Enum.map(&Map.fetch!(&1, :device_id))

    Matrex.API.delete_devices(session, %{devices: device_ids}, %{type: "m.id.user", user: username()}, password())
  end

  def session do
    Repo.one!(Matrex.Session)
  end
end

import ShellHelpers
import Ecto.Query
alias Matrex.Repo
alias Matrex.Account
alias Matrex.AccountManager
alias Matrex.API
alias Matrex.Device
alias Matrex.DeviceKeys
alias Matrex.DeviceOneTimeKey
alias Matrex.User
alias Matrex.Session
