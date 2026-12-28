defmodule Aoc.Day03 do
  @moduledoc """
  Day 3: how many squares have a tree in each of their four corners, parallel to the map or at any rotation.
  """

  alias Aoc.{Day, Part, Result, Text}
  alias Aoc.Day03.Best

  def day do
    %Day{
      number: 3,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1},
        %Part{naive: &part_two_naive/1, reference: &part_two/1, best: &Best.part_two/1}
      ]
    }
  end

  @spec part_one_naive(String.t()) :: Aoc.result(non_neg_integer())
  def part_one_naive(input) do
    with {:ok, forest} <- parse(input), do: {:ok, count_boxes(forest, fn _size -> 0..0 end)}
  end

  @spec part_two_naive(String.t()) :: Aoc.result(non_neg_integer())
  def part_two_naive(input) do
    with {:ok, forest} <- parse(input), do: {:ok, count_boxes(forest, fn size -> 0..(size - 1) end)}
  end

  # Every square touches each side of the upright box around it at the same offset along the side.
  # Tries every box on the map with every offset.
  defp count_boxes(%{height: height, width: width} = forest, offsets) do
    trees = trees(forest)

    for top <- 0..(height - 1),
        left <- 0..(width - 1),
        size <- 1..(min(height - top, width - left) - 1)//1,
        offset <- offsets.(size),
        MapSet.member?(trees, {top, left + offset}),
        MapSet.member?(trees, {top + offset, left + size}),
        MapSet.member?(trees, {top + size, left + size - offset}),
        MapSet.member?(trees, {top + size - offset, left}),
        reduce: 0 do
      squares -> squares + 1
    end
  end

  @spec part_one(String.t()) :: Aoc.result(non_neg_integer())
  def part_one(input), do: solve(input, fn _lowest -> 0 end)

  @spec part_two(String.t()) :: Aoc.result(non_neg_integer())
  def part_two(input), do: solve(input, fn lowest -> lowest end)

  defp solve(input, max_down) do
    with {:ok, forest} <- parse(input) do
      trees = trees(forest)
      {:ok, count_squares(forest, fn row, column -> MapSet.member?(trees, {row, column}) end, max_down)}
    end
  end

  # Of the four sides of a square, walked clockwise, exactly one goes right and not up. Pairs every tree with the
  # trees at the other end of such a side, so it finds each square once. `max_down` narrows how far down a side may
  # go, given the most that keeps the square on the map. `tree?` is asked only about cells of the map.
  @doc false
  def count_squares(%{height: height, columns: columns}, tree?, max_down) do
    for row <- 0..(height - 1),
        column <- columns[row],
        down <- 0..max_down.(min(column, height - 1 - row)),
        reduce: 0 do
      squares ->
        # Further right, the lowest corner would be below the map.
        last = column + height - 1 - row - down
        squares + count_sides(columns[row + down], row, column, down, last, tree?)
    end
  end

  # The squares whose first side goes from the tree at `row`, `column` to one of `ends`, columns in the row `down` below.
  defp count_sides([end_column | ends], row, column, down, last, tree?) when end_column <= column,
    do: count_sides(ends, row, column, down, last, tree?)

  defp count_sides([end_column | ends], row, column, down, last, tree?) when end_column <= last do
    right = end_column - column
    square? = tree?.(row + right, column - down) and tree?.(row + down + right, end_column - down)
    count_sides(ends, row, column, down, last, tree?) + if(square?, do: 1, else: 0)
  end

  defp count_sides(_none_up_to_last, _row, _column, _down, _last, _tree?), do: 0

  defp trees(%{columns: columns}) do
    for {row, columns} <- columns, column <- columns, into: MapSet.new(), do: {row, column}
  end

  # `rows` are the lines as text; `columns` maps each row to the columns of its trees, ascending.
  @doc false
  def parse(input) do
    with [first | _] = rows <- Text.words(input),
         width = byte_size(first),
         {:ok, columns} <- Result.map(rows, &tree_columns(&1, width)) do
      columns = for {columns, row} <- Enum.with_index(columns), into: %{}, do: {row, columns}
      {:ok, %{height: length(rows), width: width, rows: rows, columns: columns}}
    else
      [] -> {:error, :no_answer}
      {:error, _} = error -> error
    end
  end

  defp tree_columns(row, width) when byte_size(row) == width, do: tree_columns(row, 0, [])
  defp tree_columns(_ragged, _width), do: {:error, :malformed}

  defp tree_columns(<<?., rest::binary>>, column, trees), do: tree_columns(rest, column + 1, trees)
  defp tree_columns(<<?#, rest::binary>>, column, trees), do: tree_columns(rest, column + 1, [column | trees])
  defp tree_columns("", _column, trees), do: {:ok, Enum.reverse(trees)}
  defp tree_columns(_unknown_cell, _column, _trees), do: {:error, :malformed}
end
