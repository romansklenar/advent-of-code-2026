defmodule Aoc.Parallel do
  @moduledoc """
  Days 10 and 12 on several cores: the best version with its independent pieces in processes of their own.

  Not a version to compare with other languages, whose solutions all use one core. No other part has pieces that take
  milliseconds. Erlang uses as many cores as it may; `taskset` limits them.
  """

  alias Aoc.{Day10, Day12, Result}

  @doc "Day 10, part two: each region has a search of its own."
  @spec day10_part_two(String.t()) :: Aoc.result(integer())
  def day10_part_two(input), do: Day10.solve_broadcasts(input, Day10.limit(), &Day10.Best.search/2, &reduce_regions/3)

  # Every region starts with the whole limit, and only their sum must keep to it. So several at once may need more memory
  # than one after another.
  defp reduce_regions(regions, {1, limit}, fun) do
    with {:ok, results} <- map(regions, &fun.(&1, {1, limit})) do
      used = Enum.sum_by(results, fn {_, left} -> limit - left end)

      with :ok <- Result.check(used <= limit, :unsupported),
           do: {:ok, {Enum.product_by(results, &elem(&1, 0)), limit - used}}
    end
  end

  @doc "Day 12: the rooms of a level need only the level below."
  @spec day12_part_one(String.t()) :: Aoc.result(non_neg_integer())
  def day12_part_one(input), do: Day12.solve(input, Day12.expansions(), &Day12.Best.measure/3, &map/2)

  # `Aoc.Result.map/2` with a process for each item, as many at a time as there are cores.
  defp map(items, fun) do
    items
    |> Task.async_stream(fun, timeout: :infinity)
    |> Result.map(fn {:ok, result} -> result end)
  end
end
