defmodule Matrex.Repo.Migrations.CreateOneTimeKeysTable do
  use Ecto.Migration

  def change do
    create table(:one_time_keys) do
      add :data, :binary, null: false
    end
  end
end
