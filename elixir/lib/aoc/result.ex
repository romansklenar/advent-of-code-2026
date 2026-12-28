defmodule Aoc.Result do
  @moduledoc "What `with` does not cover: conditions, and functions that may fail, applied to a whole collection."

  @doc "Goes on in a `with` only if a condition holds: `:ok`, else this kind of error."
  @spec check(boolean(), Aoc.error_kind()) :: :ok | {:error, Aoc.error_kind()}
  def check(true, _kind), do: :ok
  def check(false, kind), do: {:error, kind}

  @doc "Maps `fun` over `items` and stops at the first error: `{:ok, values}` in order, or that error."
  @spec map(Enumerable.t(item), (item -> Aoc.result(value))) :: Aoc.result([value])
        when item: term(), value: term()
  def map(items, fun) do
    with {:ok, reversed} <-
           reduce(items, [], fn item, values ->
             with {:ok, value} <- fun.(item), do: {:ok, [value | values]}
           end),
         do: {:ok, Enum.reverse(reversed)}
  end

  @doc "`Enum.reduce/3` for a function that returns `{:ok, accumulator}` or an error, which ends it."
  @spec reduce(Enumerable.t(item), acc, (item, acc -> Aoc.result(acc))) :: Aoc.result(acc)
        when item: term(), acc: term()
  def reduce(items, initial, fun) do
    Enum.reduce_while(items, {:ok, initial}, fn item, {:ok, acc} ->
      case fun.(item, acc) do
        {:ok, _} = ok -> {:cont, ok}
        {:error, _} = error -> {:halt, error}
      end
    end)
  end
end
