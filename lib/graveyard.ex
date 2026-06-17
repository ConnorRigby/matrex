defmodule Matrex.Graveyard do
  import Ecto.Query

  def save_keys(%{created: created, removed: removed} = _keys) do
    multi =
      removed
      |> Enum.with_index()
      |> Enum.reduce(Ecto.Multi.new(), fn {key, index}, multi ->
        Ecto.Multi.run(multi, {:remove, index}, fn repo, _ ->
          if otk = repo.one(from(otk in Matrex.Account.OneTimeKeys, where: otk.data == ^key)) do
            repo.delete(otk)
          else
            {:ok, nil}
          end
        end)
      end)

    multi =
      created
      |> Enum.with_index()
      |> Enum.reduce(multi, fn {key, index}, multi ->
        Ecto.Multi.run(multi, {:create, index}, fn repo, _ ->
          repo.insert(%Matrex.Account.OneTimeKeys{data: key})
        end)
      end)

    case Matrex.Repo.transact(multi) do
      {:ok, result} ->
        Enum.filter(result, fn
          {{:remove, _}, _} -> false
          {{:create, _}, _} -> true
        end)
        |> Enum.map(fn {_, key} -> key end)
    end
  end
end
