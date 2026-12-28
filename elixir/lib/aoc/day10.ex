defmodule Aoc.Day10 do
  @moduledoc """
  Day 10: the fewest instructions that bring every robot of a region into a shelter.

  Crystals must divide a region into compartments with one robot each, as they do in the example. Two
  robots in one compartment could block each other, which the puzzle leaves open for broadcasts, so
  both parts refuse them as `:unsupported`.
  """

  alias Aoc.{Day, Parallel, Part, Result, Text}
  alias Aoc.Day10.Best

  def day do
    %Day{
      number: 10,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1},
        %Part{
          naive: &part_two_naive/1,
          reference: &part_two/1,
          best: &Best.part_two/1,
          parallel: &Parallel.day10_part_two/1
        }
      ]
    }
  end

  # Tiles (`{row, column}`) in the order up, down, left, right.
  @directions [{-1, 0}, {1, 0}, {0, -1}, {0, 1}]

  # The naive search refuses an input with more ways to place its robots, times their number.
  @naive_limit 500_000

  # A table for two robots costs more than it saves when their compartments are large.
  @pair_limit 4_096

  # What part two may do for the whole input: every queued position counts once per table that its estimate
  # reads, which is also at least once per robot, and every entry of a table for two robots counts once.
  @limit 8_388_608

  @doc false
  def limit, do: @limit

  @spec part_one_naive(String.t(), non_neg_integer()) :: Aoc.result(integer())
  def part_one_naive(input, limit \\ @naive_limit), do: solve_naive(input, limit, &move_one/2)

  @spec part_two_naive(String.t(), non_neg_integer()) :: Aoc.result(integer())
  def part_two_naive(input, limit \\ @naive_limit), do: solve_naive(input, limit, &move_all/2)

  # A breadth-first search over the tiles of all robots together, on the map itself.
  defp solve_naive(input, limit, moves) do
    with {:ok, regions} <- parse(input),
         {:ok, groups} <- Result.map(regions, &compartments/1),
         :ok <- Result.check(placements(groups) <= limit, :unsupported),
         {:ok, fewest} <- Result.map(regions, &fewest_naive(&1, moves)),
         do: {:ok, Enum.product(fewest)}
  end

  defp placements(groups) do
    Enum.sum_by(groups, &(length(&1) * Enum.product_by(&1, fn compartment -> length(compartment.tiles) end)))
  end

  defp fewest_naive(region, moves) do
    robots = robots(region)
    search_naive([robots], MapSet.new([robots]), 0, region, moves)
  end

  defp search_naive([], _seen, _made, _region, _moves), do: {:error, :no_answer}

  defp search_naive(level, seen, made, region, moves) do
    if Enum.any?(level, &Enum.all?(&1, fn tile -> region[tile] == ?S end)) do
      {:ok, made}
    else
      next = for robots <- level, moved <- moves.(robots, region), uniq: true, do: moved
      next = Enum.reject(next, &MapSet.member?(seen, &1))
      search_naive(next, MapSet.union(seen, MapSet.new(next)), made + 1, region, moves)
    end
  end

  defp move_one(robots, region) do
    for {robot, index} <- Enum.with_index(robots), direction <- @directions do
      List.replace_at(robots, index, move(robot, direction, region))
    end
  end

  defp move_all(robots, region) do
    for direction <- @directions, do: Enum.map(robots, &move(&1, direction, region))
  end

  # Robots never meet, so the fewest instructions are the sum of their distances.
  @spec part_one(String.t()) :: Aoc.result(integer())
  def part_one(input) do
    with {:ok, regions} <- parse(input),
         {:ok, groups} <- sheltered_groups(regions),
         do: {:ok, Enum.product_by(groups, &Enum.sum_by(&1, fn compartment -> compartment.nearest end))}
  end

  @spec part_two(String.t(), non_neg_integer()) :: Aoc.result(integer())
  def part_two(input, limit \\ @limit), do: solve_broadcasts(input, limit, &search/2)

  @doc false
  # Part two with this `search` for the fewest broadcasts of one group, which the best version replaces. The parallel one
  # also replaces the way from group to group.
  def solve_broadcasts(input, limit, search, reduce \\ &Result.reduce/3) do
    with {:ok, regions} <- parse(input),
         {:ok, groups} <- sheltered_groups(regions),
         {:ok, {product, _left}} <- reduce.(groups, {1, limit}, &multiply_broadcasts(&1, &2, search)),
         do: {:ok, product}
  end

  # The compartments of every region, if each of them has a shelter.
  defp sheltered_groups(regions) do
    with {:ok, groups} <- Result.map(regions, &compartments/1) do
      sheltered? = Enum.all?(groups, &Enum.all?(&1, fn compartment -> compartment.nearest != nil end))
      if sheltered?, do: {:ok, groups}, else: {:error, :no_answer}
    end
  end

  defp multiply_broadcasts(compartments, {product, left}, search) do
    compartments = Enum.map(compartments, &automaton/1)

    with {:ok, tables, left} <- tables(compartments, left),
         group = %{
           robots: length(compartments),
           sizes: Enum.map(compartments, & &1.size),
           moves: Enum.map(compartments, & &1.moves),
           tables: tables
         },
         {:ok, broadcasts, left} <- search.(group, left),
         do: {:ok, {product * broadcasts, left}}
  end

  # A* over the positions of all robots, each packed into one integer (see `pack/2`). `queue` maps
  # broadcasts made + estimated to a stack of `{made, position}`, `made` a position to the fewest
  # broadcasts to it so far. Every robot starts on tile 0 of its compartment.
  @doc false
  def search(group, left) do
    case estimate(List.duplicate(0, group.robots), group.tables) do
      :never -> {:error, :no_answer}
      total -> search(%{total => [{0, 0}]}, total, %{0 => 0}, group, left)
    end
  end

  defp search(_queue, _total, _made, _group, left) when left < 0, do: {:error, :unsupported}

  defp search(queue, total, made, group, left) do
    case queue do
      # Nothing left to estimate: every robot is in a shelter.
      %{^total => [{^total, _position} | _]} ->
        {:ok, total, left}

      %{^total => [{count, position} | rest]} ->
        queue = if rest == [], do: Map.delete(queue, total), else: %{queue | total => rest}

        if made[position] < count do
          search(queue, total, made, group, left)
        else
          {queue, made, left} = broadcast(position, count + 1, queue, made, group, left)
          search(queue, total, made, group, left)
        end

      _ when queue == %{} ->
        {:error, :no_answer}

      # The estimate falls by at most one per broadcast, so no total is ever below this one.
      _ ->
        search(queue, total + 1, made, group, left)
    end
  end

  defp broadcast(position, count, queue, made, group, left) do
    moves = moves(position, group.sizes, group.moves)

    for direction <- 0..3, reduce: {queue, made, left} do
      {queue, made, left} ->
        tiles = Enum.map(moves, &elem(&1, direction))
        position = pack(tiles, group.sizes)

        with true <- count < Map.get(made, position, :never),
             estimated when estimated != :never <- estimate(tiles, group.tables) do
          entry = {count, position}
          queue = Map.update(queue, count + estimated, [entry], &[entry | &1])
          {queue, Map.put(made, position, count), left - length(group.tables)}
        else
          _ -> {queue, made, left}
        end
    end
  end

  # The number whose digits are the tiles, the first robot's the lowest; the base of a digit is the
  # size of the compartment.
  defp pack([], []), do: 0
  defp pack([tile | tiles], [size | sizes]), do: tile + size * pack(tiles, sizes)

  @doc false
  # Where each robot of a position gets to, in every direction.
  def moves(0, [], []), do: []

  def moves(position, [size | sizes], [moves | rest]),
    do: [elem(moves, rem(position, size)) | moves(div(position, size), sizes, rest)]

  @doc false
  # The most broadcasts that a robot alone or a pair needs; the whole group needs no fewer. `:never`
  # is the maximum if any of them has no way, as an atom is greater than every number.
  def estimate(tiles, tables) do
    tiles = List.to_tuple(tiles)

    Enum.reduce(tables, 0, fn {first, second, size, distances}, most ->
      max(most, Map.get(distances, elem(tiles, first) + size * elem(tiles, second), :never))
    end)
  end

  # `{first, second, size, distances}`: the fewest broadcasts that shelter these two robots, by their
  # packed tiles. For a robot alone the size is 0, so that the second tile does not count.
  defp tables(compartments, left) when length(compartments) * length(compartments) > left, do: {:error, :unsupported}

  defp tables(compartments, left) do
    indexed = Enum.with_index(compartments)
    alone = for {compartment, index} <- indexed, do: {index, index, 0, compartment.distances}

    pairs =
      for {a, first} <- indexed,
          {b, second} <- indexed,
          first < second,
          a.size * b.size <= @pair_limit,
          do: {a, first, b, second}

    left = left - Enum.sum_by(pairs, fn {a, _, b, _} -> a.size * b.size end)

    if left < 0 do
      {:error, :unsupported}
    else
      {:ok, alone ++ for({a, first, b, second} <- pairs, do: {first, second, a.size, distances(a, b)}), left}
    end
  end

  defp distances(a, b) do
    shelters = for first <- a.shelters, second <- b.shelters, do: first + a.size * second

    backwards(shelters, fn position ->
      from_first = elem(a.origins, rem(position, a.size))
      from_second = elem(b.origins, div(position, a.size))

      for direction <- 0..3,
          first <- elem(from_first, direction),
          second <- elem(from_second, direction),
          do: first + a.size * second
    end)
  end

  # The distance of everything from which `goals` can be reached. `origins` lists what one
  # instruction can bring to a place.
  defp backwards(goals, origins), do: backwards(goals, 1, Map.from_keys(goals, 0), origins)

  defp backwards([], _distance, distances, _origins), do: distances

  defp backwards(level, distance, distances, origins) do
    {next, distances} =
      for place <- level, origin <- origins.(place), reduce: {[], distances} do
        {next, distances} when is_map_key(distances, origin) -> {next, distances}
        {next, distances} -> {[origin | next], Map.put(distances, origin, distance)}
      end

    backwards(next, distance + 1, distances, origins)
  end

  # Numbers the tiles of a compartment from 0, where the robot stands. `moves` and `origins` give for
  # each tile, then each direction, the tile a move leads to and those it can come from.
  defp automaton(%{tiles: tiles, region: region}) do
    numbers = tiles |> Enum.with_index() |> Map.new()
    origins = by_number(tiles, &origins(&1, &2, numbers))
    shelters = for tile <- tiles, region[tile] == ?S, do: numbers[tile]

    %{
      size: map_size(numbers),
      shelters: shelters,
      moves: by_number(tiles, &numbers[move(&1, &2, numbers)]),
      origins: origins,
      distances: backwards(shelters, &Enum.concat(Tuple.to_list(elem(origins, &1))))
    }
  end

  defp by_number(tiles, fun) do
    List.to_tuple(for tile <- tiles, do: List.to_tuple(for direction <- @directions, do: fun.(tile, direction)))
  end

  # The neighbour on the other side, and the tile itself where the way is blocked.
  defp origins({row, column} = tile, {down, right} = direction, numbers) do
    before = {row - down, column - right}
    blocked = if move(tile, direction, numbers) == tile, do: [numbers[tile]], else: []
    if neighbour = numbers[before], do: [neighbour | blocked], else: blocked
  end

  defp compartments(region), do: Result.map(robots(region), &compartment(&1, region))

  # The tiles a robot can reach, its own first, and how far the nearest shelter is (nil: there is none).
  defp compartment(robot, region) do
    reached = flood([robot], 0, [], MapSet.new([robot]), region)

    if Enum.any?(reached, fn {tile, _} -> tile != robot and region[tile] == ?@ end) do
      {:error, :unsupported}
    else
      nearest = Enum.find_value(reached, fn {tile, distance} -> if region[tile] == ?S, do: distance end)
      {:ok, %{region: region, tiles: Enum.map(reached, &elem(&1, 0)), nearest: nearest}}
    end
  end

  # Every tile from `level` on with its distance, the nearest first.
  defp flood([], _distance, reached, _seen, _region), do: Enum.reverse(reached)

  defp flood(level, distance, reached, seen, region) do
    reached = Enum.reduce(level, reached, &[{&1, distance} | &2])

    {next, seen} =
      for tile <- level, direction <- @directions, to = move(tile, direction, region), reduce: {[], seen} do
        {next, seen} -> if MapSet.member?(seen, to), do: {next, seen}, else: {[to | next], MapSet.put(seen, to)}
      end

    flood(next, distance + 1, reached, seen, region)
  end

  defp robots(region), do: Enum.sort(for {tile, ?@} <- region, do: tile)

  # Where an instruction brings a robot: it stays when a crystal is in the way.
  defp move({row, column} = tile, {down, right}, region) do
    to = {row + down, column + right}
    if is_map_key(region, to), do: to, else: tile
  end

  # A region is a map of its tiles without the crystals. What is missing blocks the way, so a region
  # needs no border and its rows may differ in length.
  defp parse(input) do
    lines = for line <- :binary.split(input, "\n", [:global]), do: trim_end(line)

    if Enum.all?(lines, &Text.all_bytes?(&1, fn byte -> byte in ~c"#.@S" end)) do
      regions = for [first | _] = rows <- Enum.chunk_by(lines, &(&1 == "")), first != "", do: region(rows)
      if regions == [], do: {:error, :no_answer}, else: {:ok, regions}
    else
      {:error, :malformed}
    end
  end

  defp trim_end(line) do
    last = byte_size(line) - 1
    if last >= 0 and :binary.at(line, last) <= ?\s, do: trim_end(binary_part(line, 0, last)), else: line
  end

  defp region(rows) do
    for {line, row} <- Enum.with_index(rows),
        {byte, column} <- Enum.with_index(:binary.bin_to_list(line)),
        byte != ?#,
        into: %{},
        do: {{row, column}, byte}
  end
end
