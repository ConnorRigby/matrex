defmodule Matrex.Repo.Migrations.CreateDeviceKeysTable do
  use Ecto.Migration

  def change do
    create table(:device_keys, primary_key: false) do
      add :keys, :json, null: false
      add :algorithms, {:array, :string}, null: false
      add :device_id, references(:devices, column: :device_id, type: :string), null: false
      add :user_id, references(:users, column: :user_id, type: :string), null: false
      timestamps()
    end
    create unique_index(:device_keys, [:device_id, :user_id])
    create unique_index(:device_keys, :keys)
  end
end
