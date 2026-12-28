defmodule Aoc.Day09.Best do
  @moduledoc """
  The deduction of the reference on a mutable array (`:atomics`) with one number for each tile.

  A tile holds the bits of its open sides and, four bits higher, of its joined ones; an obstruction and a border of
  one tile around the board are 0. There is no search: a board that needs one goes to the reference.
  """

  import Bitwise

  alias Aoc.Day09

  @up 1
  @right 2
  @down 4
  @left 8
  @all_open @up ||| @right ||| @down ||| @left

  @bits %{up: @up, right: @right, down: @down, left: @left}

  # By a set of sides: how many they are, and the print time of the shape that joins them.
  @sizes List.to_tuple(for sides <- 0..15, do: Enum.count([@up, @right, @down, @left], &((&1 &&& sides) != 0)))
  @print_times %{
    (@up ||| @down) => 2,
    (@left ||| @right) => 3,
    (@down ||| @right) => 5,
    (@down ||| @left) => 7,
    (@up ||| @right) => 11,
    (@up ||| @left) => 13
  }

  @spec part_one(String.t()) :: Aoc.result(integer())
  def part_one(input) do
    with {:ok, traces} <- Day09.parse(input), {:ok, board} <- deduce(traces, false) do
      {:ok, print_time(traces, board, 0)}
    end
  end

  @spec part_two(String.t()) :: Aoc.result(integer())
  def part_two(input) do
    with {:ok, [_ | _] = traces} <- Day09.parse(input), {:ok, board} <- deduce(traces, true) do
      if Enum.any?(traces, fn {tile, _} -> (at(board, index(board, tile)) &&& @all_open) != 0 end),
        do: Day09.part_two(input),
        else: {:ok, print_time(traces, board, 0)}
    else
      {:ok, []} -> {:error, :no_answer}
      error -> error
    end
  end

  defp deduce([], _circuit?), do: {:ok, nil}

  defp deduce(traces, circuit?) do
    width = traces |> Enum.map(fn {{_, column}, _} -> column + 2 end) |> Enum.max()
    {{last_row, _}, _} = List.last(traces)
    size = (last_row + 3) * width

    board = %{
      width: width,
      steps: [{@up, -width}, {@right, 1}, {@down, width}, {@left, -1}],
      tiles: :atomics.new(size, signed: false),
      # The other end of the path that ends here; 0 for a trace on its own.
      ends: if(circuit?, do: :atomics.new(size, signed: false)),
      joins: :counters.new(1, []),
      count: length(traces)
    }

    indices = Enum.map(traces, fn {tile, _} -> index(board, tile) end)
    Enum.each(indices, &:atomics.put(board.tiles, &1, @all_open))
    for i <- indices, {side, step} <- board.steps, at(board, i + step) == 0, do: :atomics.sub(board.tiles, i, side)

    given = for {tile, [_, _] = shape} <- traces, side <- shape, do: {index(board, tile), @bits[side]}

    case given |> join_given(board, indices) |> settle(board) do
      :ok -> {:ok, board}
      :contradiction -> {:error, :no_answer}
    end
  end

  defp join_given([], _board, stack), do: stack

  defp join_given([{i, side} | given], board, stack) do
    tile = at(board, i)

    cond do
      (tile &&& side <<< 4) != 0 -> join_given(given, board, stack)
      (tile &&& side) != 0 -> join_given(given, board, join(board, i, side, stack))
      true -> :contradiction
    end
  end

  defp settle(:contradiction, _board), do: :contradiction
  defp settle([], _board), do: :ok

  defp settle([i | stack], board) do
    tile = at(board, i)
    open = tile &&& @all_open

    case {elem(@sizes, tile >>> 4), elem(@sizes, open)} do
      {2, 0} -> settle(stack, board)
      {2, _} -> board.steps |> cut_open(i, open, board, stack) |> settle(board)
      {joined, left} when joined + left == 2 -> board.steps |> join_open(i, open, board, stack) |> settle(board)
      {joined, left} when joined < 2 and joined + left > 2 -> settle(stack, board)
      _three_joined_or_too_few_left -> :contradiction
    end
  end

  defp cut_open([], _i, _open, _board, stack), do: stack

  defp cut_open([{side, step} | steps], i, open, board, stack) when (open &&& side) != 0,
    do: cut_open(steps, i, open, board, cut(board, i, side, step, stack))

  defp cut_open([_ | steps], i, open, board, stack), do: cut_open(steps, i, open, board, stack)

  defp cut(board, i, side, step, stack) do
    :atomics.sub(board.tiles, i, side)
    :atomics.sub(board.tiles, i + step, opposite(side))
    [i + step | stack]
  end

  defp join_open([], _i, _open, _board, stack), do: stack

  # A join can cut an open side of the same tile, so look at the tile again.
  defp join_open([{side, _} | steps], i, open, board, stack) when (open &&& side) != 0 do
    if (at(board, i) &&& side) != 0,
      do: join_open(steps, i, open, board, join(board, i, side, stack)),
      else: :contradiction
  end

  defp join_open([_ | steps], i, open, board, stack), do: join_open(steps, i, open, board, stack)

  defp join(board, i, side, stack) do
    next = i + step(board, side)
    # From open to joined: the bit moves up by four.
    :atomics.add(board.tiles, i, side * 15)
    :atomics.add(board.tiles, next, opposite(side) * 15)
    connect_paths(board, i, next, [next | stack])
  end

  defp connect_paths(%{ends: nil}, _i, _next, stack), do: stack

  defp connect_paths(%{ends: ends} = board, i, next, stack) do
    first = other_end(ends, i)
    last = other_end(ends, next)
    :atomics.put(ends, first, last)
    :atomics.put(ends, last, first)
    :counters.add(board.joins, 1, 1)
    to_join = board.count - :counters.get(board.joins, 1)

    if to_join > 1, do: cut_between(board, first, last, stack), else: stack
  end

  defp other_end(ends, i) do
    case :atomics.get(ends, i) do
      0 -> i
      other -> other
    end
  end

  # The ends of a path must not join each other before it holds every trace.
  defp cut_between(board, first, last, stack) do
    case List.keyfind(board.steps, last - first, 1) do
      {side, step} ->
        if (at(board, first) &&& side) != 0, do: cut(board, first, side, step, [first | stack]), else: stack

      nil ->
        stack
    end
  end

  defp print_time([], _board, sum), do: sum

  defp print_time([{{row, column} = tile, _} | traces], board, sum) do
    joined = at(board, index(board, tile)) >>> 4
    print_time(traces, board, sum + Map.get(@print_times, joined, 0) * (1 + row + 1000 * column))
  end

  defp at(board, i), do: :atomics.get(board.tiles, i)
  defp index(board, {row, column}), do: (row + 1) * board.width + column + 2

  defp step(%{steps: [{_, step}, _, _, _]}, @up), do: step
  defp step(_board, @right), do: 1
  defp step(%{width: width}, @down), do: width
  defp step(_board, @left), do: -1

  defp opposite(side) when side < @down, do: side <<< 2
  defp opposite(side), do: side >>> 2
end
