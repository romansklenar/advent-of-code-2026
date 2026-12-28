defmodule Aoc.Day12 do
  @moduledoc """
  Day 12: the fewest steps across a workshop whose rooms are made of rooms, ten levels deep.

  The map is far too large to draw. But a block of it, of any size, can only be entered through the doors in the
  middle of its four sides, so the steps between those doors describe it completely. Those of a large block follow
  from those of the smaller blocks inside. There is only part one.
  """

  alias Aoc.{Day, Parallel, Part, Result, Text}
  alias Aoc.Day12.Best

  def day do
    %Day{
      number: 12,
      parts: [
        %Part{
          naive: &part_one_naive/1,
          reference: &part_one/1,
          best: &Best.part_one/1,
          parallel: &Parallel.day12_part_one/1
        }
      ]
    }
  end

  @workshop ?T

  @expansions 8

  @doc false
  def expansions, do: @expansions

  # The most cells the naive version draws.
  @naive_limit 500_000

  # From each side of a block, the other sides it leads to, with the steps between the two doors.
  # A cell is the smallest block: its four doors are the cell itself.
  @cells %{
    ?. => %{
      north: [east: 0, south: 0, west: 0],
      east: [north: 0, south: 0, west: 0],
      south: [north: 0, east: 0, west: 0],
      west: [north: 0, east: 0, south: 0]
    },
    ?# => %{}
  }

  @doc "Draws the whole map and searches it from the left column, unless it is too large."
  @spec part_one_naive(String.t(), non_neg_integer()) :: Aoc.result(non_neg_integer())
  def part_one_naive(input, expansions \\ @expansions) do
    with {:ok, rooms, size} <- parse(input),
         width = Integer.pow(size, expansions + 2),
         :ok <- Result.check(width * width <= @naive_limit, :unsupported),
         do: rooms |> draw(size, expansions) |> cross(width)
  end

  defp draw(rooms, size, expansions) do
    1..expansions//1
    |> Enum.reduce(rooms[@workshop].recursive, fn _, map -> replace(map, rooms, :recursive, size) end)
    |> replace(rooms, :mundane, size)
  end

  defp replace(map, rooms, mode, size) do
    for {{row, column}, name} <- map,
        {{inner_row, inner_column}, content} <- Map.fetch!(rooms[name], mode),
        into: %{},
        do: {{row * size + inner_row, column * size + inner_column}, content}
  end

  defp cross(map, width) do
    unvisited = for {cell, ?.} <- map, into: MapSet.new(), do: cell
    start = for row <- 0..(width - 1), cell = {row, 0}, cell in unvisited, do: cell
    walk(start, unvisited, width - 1, 0)
  end

  defp walk([], _unvisited, _last_column, _steps), do: {:error, :no_answer}

  defp walk(cells, unvisited, last_column, steps) do
    if Enum.any?(cells, fn {_, column} -> column == last_column end) do
      {:ok, steps}
    else
      unvisited = Enum.reduce(cells, unvisited, &MapSet.delete(&2, &1))

      next =
        for {row, column} <- cells,
            cell <- [{row - 1, column}, {row, column + 1}, {row + 1, column}, {row, column - 1}],
            cell in unvisited,
            uniq: true,
            do: cell

      walk(next, unvisited, last_column, steps + 1)
    end
  end

  @spec part_one(String.t(), non_neg_integer()) :: Aoc.result(non_neg_integer())
  def part_one(input, expansions \\ @expansions), do: solve(input, expansions, &measure/3)

  # The best version differs only in how it measures a block, the parallel one also in the way from room to room.
  @doc false
  def solve(input, expansions, measure, map \\ &Result.map/2) do
    with {:ok, rooms, size} <- parse(input),
         measure_all = fn names, mode, blocks -> measure_all(names, rooms, mode, map, &measure.(&1, blocks, size)) end,
         [mundane | recursive] = names_by_level(rooms, expansions),
         {:ok, blocks} <- measure_all.(mundane, :mundane, @cells),
         {:ok, %{@workshop => workshop}} <-
           Result.reduce(recursive, blocks, &measure_all.(&1, :recursive, &2)) do
      case List.keyfind(Map.get(workshop, :west, []), :east, 0) do
        {:east, steps} -> {:ok, steps}
        nil -> {:error, :no_answer}
      end
    end
  end

  # The names on the map before every expansion and after the last one; the last map comes first.
  defp names_by_level(rooms, expansions) do
    Enum.reduce(0..expansions, [[@workshop]], fn _, [names | _] = levels ->
      inside = for name <- names, {_, inner} <- rooms[name].recursive, uniq: true, do: inner
      [inside | levels]
    end)
  end

  # The blocks of one level by name. `map` gets each diagram by itself, as the parallel version copies what it gets.
  defp measure_all(names, rooms, mode, map, measure) do
    diagrams = for name <- names, do: {name, Map.fetch!(rooms[name], mode)}

    with {:ok, blocks} <-
           map.(diagrams, fn {name, diagram} ->
             with {:ok, block} <- measure.(diagram), do: {:ok, {name, block}}
           end),
         do: {:ok, Map.new(blocks)}
  end

  defp measure(diagram, blocks, size), do: describe(size, & &1, &steps_from(&1, diagram, blocks))

  # A block of `size` × `size` smaller blocks. A door is `{row, column, side}` of one of those, or the `name` the best
  # version gives it. Four doors describe the block only if no other door on its border leads to one more door there.
  @doc false
  def describe(size, name, steps_from) do
    last = size - 1
    middle = div(size, 2)

    border =
      for place <- 0..last,
          door <- [{0, place, :north}, {place, last, :east}, {last, place, :south}, {place, 0, :west}],
          into: MapSet.new(),
          do: name.(door)

    middles = [
      north: name.({0, middle, :north}),
      east: name.({middle, last, :east}),
      south: name.({last, middle, :south}),
      west: name.({middle, 0, :west})
    ]

    side_entrance? =
      border
      |> MapSet.difference(MapSet.new(Keyword.values(middles)))
      |> Enum.any?(fn door ->
        Enum.any?(steps_from.(door), fn {other, _} -> other != door and other in border end)
      end)

    if side_entrance?, do: {:error, :unsupported}, else: {:ok, steps_between(middles, steps_from)}
  end

  # The way back is as long, so three searches serve all pairs of sides.
  defp steps_between([north, east, south, west], steps_from) do
    ways =
      for [{from, start} | others] <- [[north, east, south, west], [east, south, west], [south, west]],
          reached = steps_from.(start),
          {to, door} <- others,
          steps = reached[door],
          way <- [{from, {to, steps}}, {to, {from, steps}}],
          do: way

    Enum.group_by(ways, &elem(&1, 0), &elem(&1, 1))
  end

  # Dijkstra: the fewest steps to every door that can be reached.
  defp steps_from(door, diagram, blocks), do: search(:gb_sets.singleton({0, door}), %{}, diagram, blocks)

  defp search(queue, reached, diagram, blocks) do
    if :gb_sets.is_empty(queue) do
      reached
    else
      {{steps, door}, queue} = :gb_sets.take_smallest(queue)

      # A door waits in the queue once for every way to it; only the first, shortest one counts.
      if is_map_key(reached, door) do
        search(queue, reached, diagram, blocks)
      else
        door
        |> exits(diagram, blocks)
        |> Enum.reject(fn {next, _} -> is_map_key(reached, next) end)
        |> Enum.reduce(queue, fn {next, more}, queue -> :gb_sets.add({steps + more, next}, queue) end)
        |> search(Map.put(reached, door, steps), diagram, blocks)
      end
    end
  end

  # Through the block and on into the one next door, so that the queue holds only doors to enter by. A door on the
  # border leads no further.
  defp exits({row, column, side}, diagram, blocks) do
    for {other, steps} <- Map.get(blocks[diagram[{row, column}]], side, []) do
      {next_row, next_column, _} = next = facing({row, column, other})
      if is_map_key(diagram, {next_row, next_column}), do: {next, steps + 1}, else: {{row, column, other}, steps}
    end
  end

  defp facing({row, column, :north}), do: {row - 1, column, :south}
  defp facing({row, column, :east}), do: {row, column + 1, :west}
  defp facing({row, column, :south}), do: {row + 1, column, :north}
  defp facing({row, column, :west}), do: {row, column - 1, :east}

  # The rooms by name, each with its two diagrams as maps from the cell to its content, and their common side.
  defp parse(input) do
    with {:ok, rooms} when rooms != %{} <- rooms(Text.lines_of_words(input), %{}),
         size = rooms |> Map.values() |> hd() |> Map.fetch!(:size),
         true <- Integer.mod(size, 2) == 1 and is_map_key(rooms, @workshop),
         true <- Enum.all?(rooms, fn {_, room} -> room.size == size and valid?(room, rooms) end) do
      {:ok, rooms, size}
    else
      {:ok, _no_rooms} -> {:error, :no_answer}
      _ -> {:error, :malformed}
    end
  end

  defp valid?(room, rooms) do
    Enum.all?(room.recursive, fn {_, name} -> is_map_key(rooms, name) end) and
      Enum.all?(room.mundane, fn {_, content} -> is_map_key(@cells, content) end)
  end

  defp rooms([], rooms), do: {:ok, rooms}

  defp rooms([["Room", <<?", name, ?", ?:>>] | lines], rooms) when not is_map_key(rooms, name) do
    {lines, rest} = Enum.split_while(lines, &match?([_], &1))
    size = div(length(lines), 2)
    {recursive, mundane} = lines |> Enum.concat() |> Enum.split(size)

    if size > 0 and length(mundane) == size and Enum.all?(recursive ++ mundane, &(byte_size(&1) == size)),
      do: rooms(rest, Map.put(rooms, name, %{size: size, recursive: cells(recursive), mundane: cells(mundane)})),
      else: {:error, :malformed}
  end

  defp rooms(_other_text, _rooms), do: {:error, :malformed}

  defp cells(lines) do
    for {line, row} <- Enum.with_index(lines),
        {content, column} <- Enum.with_index(:binary.bin_to_list(line)),
        into: %{},
        do: {{row, column}, content}
  end
end
