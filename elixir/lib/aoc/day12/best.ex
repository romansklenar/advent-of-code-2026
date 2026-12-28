defmodule Aoc.Day12.Best do
  @moduledoc """
  Day 12 with faster searches in a block. The ways between its doors are listed once for all of them, two doors that
  face each other are one, which has a number for a name, and a plain queue replaces the priority queue.
  """

  alias Aoc.Day12

  @spec part_one(String.t(), non_neg_integer()) :: Aoc.result(non_neg_integer())
  def part_one(input, expansions \\ Day12.expansions()), do: Day12.solve(input, expansions, &measure/3)

  @doc false
  def measure(diagram, blocks, size) do
    ways = ways(diagram, blocks, size)
    Day12.describe(size, &number(&1, size), &steps_from(&1, ways))
  end

  # From each door, the doors on the other sides of both its blocks. The steps include the one out of the block.
  defp ways(diagram, blocks, size) do
    ways =
      for {{row, column}, name} <- diagram,
          {from, others} <- blocks[name],
          door = number({row, column, from}, size),
          {to, steps} <- others,
          do: {door, {number({row, column, to}, size), steps + 1}}

    Enum.group_by(ways, &elem(&1, 0), &elem(&1, 1))
  end

  # The south door of a block is the north door of the one below it. The last blocks get neighbours for that, too.
  defp number({row, column, :north}, size), do: 2 * (row * (size + 1) + column)
  defp number({row, column, :west}, size), do: 2 * (row * (size + 1) + column) + 1
  defp number({row, column, :south}, size), do: number({row + 1, column, :north}, size)
  defp number({row, column, :east}, size), do: number({row, column + 1, :west}, size)

  # Starts one step before the door, as the step out of the last block does not count.
  defp steps_from(door, ways), do: spread([door], %{door => -1}, ways)

  # A door goes on the list again whenever a shorter way to it turns up.
  defp spread([], reached, _ways), do: reached

  defp spread(doors, reached, ways) do
    {improved, reached} =
      for door <- doors, {next, more} <- Map.get(ways, door, []), reduce: {[], reached} do
        {improved, reached} ->
          steps = Map.fetch!(reached, door) + more

          case reached do
            %{^next => known} when known <= steps -> {improved, reached}
            _ -> {[next | improved], Map.put(reached, next, steps)}
          end
      end

    spread(improved, reached, ways)
  end
end
