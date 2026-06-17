import Config

config :matrex, ecto_repos: [Matrex.Repo]
test_client = System.get_env("TEST_CLIENT")

database =
  if test_client do
    "test_client_#{test_client}.db"
  else
    "test_client.db"
  end

config :matrex, Matrex.Repo,
  database: database,
  pool_size: 1

import_config("local.exs")
