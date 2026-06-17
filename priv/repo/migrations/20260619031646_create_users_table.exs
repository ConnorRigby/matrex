defmodule Matrex.Repo.Migrations.CreateUsersTable do
  use Ecto.Migration

  def change do
    create table(:users, primary_key: false) do
      add :user_id, :string, null: false, primary_key: true
      timestamps()
    end
    create unique_index(:users, :user_id)
  end
end
