defmodule Matrex.Application do
  use Application

  def start(_type, args) do
    Supervisor.start_link(__MODULE__, args, name: Matrex.Supervisor)
  end

  def init(_) do
    config = Application.get_env(:matrex, Matrex.Client) || []

    children = [
      Matrex.Repo,
      Matrex.AccountManager,
      {Registry, keys: :unique, name: Matrex.RoomRegistry},
      Matrex.RoomSupervisor,
      {Matrex.Client, config}
    ]

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 0, max_seconds: 60)
  end
end
