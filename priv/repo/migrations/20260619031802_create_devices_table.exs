defmodule Matrex.Repo.Migrations.CreateDevicesTable do
  use Ecto.Migration

  def change do
    create table(:devices, primary_key: false) do
      add :device_id, :string, null: false, primary_key: true
      add :user_id, references(:users, column: :user_id, type: :string), null: false
      timestamps()
    end
    create unique_index(:devices, :device_id)
  end
end
