defmodule Matrex.Repo.Migrations.CreateTable do
  use Ecto.Migration

  def change do
    create table(:session, primary_key: false) do
      add :access_token, :string
      add :device_id, :binary_id, null: false, primary_key: true
      add :home_server_uri, :string, null: false
      add :home_server, :string
      add :user_id, :string
      timestamps()
    end

    execute """
    ALTER TABLE session ADD id INTEGER CHECK (ID = 1) DEFAULT 1;
    """
  end
end
