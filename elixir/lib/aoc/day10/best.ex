defmodule Aoc.Day10.Best do
  @moduledoc """
  Part two of day 10, faster for groups of large compartments.

  Without tables for pairs the estimate is weak and the search visits many positions. It then pays to
  keep the fewest broadcasts to each position in a flat `:atomics` array, and to store with every move
  what it adds to the position and the estimate. Other groups get the search of the reference.
  """

  alias Aoc.Day10

  # Bounds the array to 16 MB.
  @flat_limit 2_097_152

  @spec part_two(String.t(), non_neg_integer()) :: Aoc.result(integer())
  def part_two(input, limit \\ Day10.limit()), do: Day10.solve_broadcasts(input, limit, &search/2)

  defp search(group, left) do
    positions = Enum.product(group.sizes)

    # As many tables as robots: none for a pair.
    if length(group.tables) == group.robots and positions <= @flat_limit,
      do: search_flat(group, positions, left),
      else: Day10.search(group, left)
  end

  # As in the reference, but counts start at 1, as 0 marks a position not reached yet, and a queue
  # entry is one integer, `count * positions + position`, which leaves less to the garbage collector.
  defp search_flat(group, positions, left) do
    made = :atomics.new(positions, signed: false)
    :atomics.put(made, 1, 1)

    flat = %{
      robots: group.robots,
      sizes: group.sizes,
      moves: weighted_moves(group),
      positions: positions,
      made: made
    }

    total = 1 + Day10.estimate(List.duplicate(0, group.robots), group.tables)
    search(%{total => [positions]}, total, flat, left)
  end

  # For each robot, tile and direction: the new tile's share of the packed position and its distance.
  defp weighted_moves(group) do
    weights = Enum.scan([1 | group.sizes], &*/2)

    for {moves, weight, {_, _, _, distances}} <- Enum.zip([group.moves, weights, group.tables]) do
      weighted = Map.new(distances, fn {tile, distance} -> {tile, {weight * tile, distance}} end)
      List.to_tuple(for row <- Tuple.to_list(moves), do: List.to_tuple(for to <- Tuple.to_list(row), do: weighted[to]))
    end
  end

  defp search(_queue, _total, _flat, left) when left < 0, do: {:error, :unsupported}

  defp search(queue, total, flat, left) do
    case queue do
      %{^total => [entry | rest]} ->
        count = div(entry, flat.positions)
        position = rem(entry, flat.positions)
        queue = if rest == [], do: Map.delete(queue, total), else: %{queue | total => rest}

        cond do
          count == total ->
            {:ok, total - 1, left}

          :atomics.get(flat.made, position + 1) < count ->
            search(queue, total, flat, left)

          true ->
            moves = Day10.moves(position, flat.sizes, flat.moves)
            {queue, left} = broadcast(0, moves, count + 1, queue, flat, left)
            search(queue, total, flat, left)
        end

      _ when queue == %{} ->
        {:error, :no_answer}

      _ ->
        search(queue, total + 1, flat, left)
    end
  end

  # In this direction and those after it.
  defp broadcast(4, _moves, _count, queue, _flat, left), do: {queue, left}

  defp broadcast(direction, moves, count, queue, flat, left) do
    {position, estimated} = follow(moves, direction, 0, 0)
    known = :atomics.get(flat.made, position + 1)

    if known == 0 or count < known do
      :atomics.put(flat.made, position + 1, count)
      entry = count * flat.positions + position
      queue = Map.update(queue, count + estimated, [entry], &[entry | &1])
      broadcast(direction + 1, moves, count, queue, flat, left - flat.robots)
    else
      broadcast(direction + 1, moves, count, queue, flat, left)
    end
  end

  # Where a broadcast in this direction leads, and the farthest robot's distance from there.
  defp follow([], _direction, position, farthest), do: {position, farthest}

  defp follow([moves | rest], direction, position, farthest) do
    {share, distance} = elem(moves, direction)
    follow(rest, direction, position + share, max(farthest, distance))
  end
end
