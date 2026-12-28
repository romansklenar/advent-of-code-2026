defmodule Aoc.Day03.Best do
  @moduledoc "Day 3, part two: the reference's search with the map as a tuple of rows, which needs no hashing."

  alias Aoc.Day03

  @spec part_two(String.t()) :: Aoc.result(non_neg_integer())
  def part_two(input) do
    with {:ok, forest} <- Day03.parse(input) do
      cells = forest.rows |> Enum.map(&List.to_tuple(:binary.bin_to_list(&1))) |> List.to_tuple()
      tree? = fn row, column -> elem(elem(cells, row), column) == ?# end
      {:ok, Day03.count_squares(forest, tree?, fn lowest -> lowest end)}
    end
  end
end
