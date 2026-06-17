defmodule Matrex.Repo.Migrations.CreateDeviceOneTimeKeysTable do
  use Ecto.Migration

  def change do
    create table(:device_one_time_keys, primary_key: false) do
      add :id, :binary_id, primary_key: true, null: false
      add :name, :string, null: false
      add :key, :string, null: false
      add :signatures, :json, null: false
      add :device_id, references(:devices, column: :device_id, type: :string), null: false
      add :user_id, references(:users, column: :user_id, type: :string), null: false
      timestamps()
    end
    create unique_index(:device_one_time_keys, :id)
    create unique_index(:device_one_time_keys, [:key])
  end
end
