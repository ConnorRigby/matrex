defmodule Matrex.Repo.Migrations.AddDeviceAndUserToAccount do
  use Ecto.Migration

  def change do
    alter table(:account) do
      # add :device_id, references(:devices, column: :device_id, type: :string)
      # add :user_id, references(:users, column: :user_id, type: :string)
      add :device_id, :string
      add :user_id, :string
    end
  end
end
