defmodule Aoc.Day06 do
  @moduledoc """
  Day 6: untangles a square grid of lights, given only as a list of wires.

  Every layout returns the grid as rows of IDs, turned or flipped in any way; neither part depends on which.
  """

  alias Aoc.{Day, Part, Result, Text}

  def day do
    %Day{
      number: 6,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1},
        %Part{naive: &part_two_naive/1, reference: &part_two/1}
      ]
    }
  end

  @anchors %{1 => {47, 30}, 2 => {29, 59}, 3 => {56, 35}}
  @wanted 2026

  @spec part_one_naive(String.t()) :: Aoc.result(integer())
  def part_one_naive(input) do
    with {:ok, rows} <- untangle(input, &lay_out_naive/2), do: middle(rows)
  end

  @spec part_two_naive(String.t(), map(), integer()) :: Aoc.result(String.t())
  def part_two_naive(input, anchors \\ @anchors, wanted \\ @wanted) do
    with {:ok, rows} <- untangle(input, &lay_out_naive/2), do: locate(rows, anchors, wanted)
  end

  # The distances to two corners on the same side give a light's row and column.
  defp lay_out_naive(wires, neighbours) do
    with [corner | others] <- corners(neighbours),
         from_corner = distances(neighbours, corner),
         true <- map_size(from_corner) == map_size(neighbours),
         [_ | _] <- others do
      other = Enum.min_by(others, &{from_corner[&1], &1})
      from_other = distances(neighbours, other)
      last = from_corner[other]

      places =
        Map.new(from_corner, fn {light, distance} ->
          row = div(distance + from_other[light] - last, 2)
          {light, {row, distance - row}}
        end)

      if grid_naive?(places, wires, last + 1), do: {:ok, to_rows(places, last + 1)}, else: {:error, :malformed}
    else
      _ -> {:error, :malformed}
    end
  end

  defp distances(neighbours, start), do: distances(neighbours, [start], 0, %{start => 0})

  defp distances(_neighbours, [], _distance, seen), do: seen

  defp distances(neighbours, lights, distance, seen) do
    next = for light <- lights, light <- neighbours[light], not is_map_key(seen, light), uniq: true, do: light
    distances(neighbours, next, distance + 1, Enum.into(next, seen, &{&1, distance + 1}))
  end

  # The number of lights comes first: a long row with a tooth on each light would make a huge square.
  defp grid_naive?(places, wires, side) do
    map_size(places) == side * side and
      Enum.sort(Map.values(places)) == for(row <- 0..(side - 1), column <- 0..(side - 1), do: {row, column}) and
      length(wires) == wires_of_grid(side) and
      Enum.all?(wires, fn {a, b} -> adjacent?(places[a], places[b]) end)
  end

  defp adjacent?({row_a, column_a}, {row_b, column_b}), do: abs(row_a - row_b) + abs(column_a - column_b) == 1

  defp to_rows(places, side) do
    places |> Map.keys() |> Enum.sort_by(&places[&1]) |> Enum.chunk_every(side)
  end

  @spec part_one(String.t()) :: Aoc.result(integer())
  def part_one(input) do
    with {:ok, rows} <- untangle(input, &lay_out/2), do: middle(rows)
  end

  @spec part_two(String.t(), map(), integer()) :: Aoc.result(String.t())
  def part_two(input, anchors \\ @anchors, wanted \\ @wanted) do
    with {:ok, rows} <- untangle(input, &lay_out/2), do: locate(rows, anchors, wanted)
  end

  # Takes the first light that will do, without asking whether there was another: `grid?` finds out.
  defp lay_out(wires, neighbours) do
    with [corner | _] <- corners(neighbours),
         {:ok, top, placed} <- follow_edge(corner, neighbours, MapSet.new([corner]), [corner]),
         rows = [top | rows_below(top, neighbours, placed)],
         true <- grid?(rows, wires, neighbours) do
      {:ok, rows}
    else
      _ -> {:error, :malformed}
    end
  end

  # From a corner along the edge to the next corner.
  defp follow_edge(light, neighbours, placed, row) do
    case Enum.find(neighbours[light], &(on_edge?(neighbours[&1]) and &1 not in placed)) do
      nil ->
        {:error, :malformed}

      next ->
        row = [next | row]
        placed = MapSet.put(placed, next)
        if match?([_, _], neighbours[next]), do: {:ok, row, placed}, else: follow_edge(next, neighbours, placed, row)
    end
  end

  # Matching, not `length/1`, which would count all wires of a light that has thousands.
  defp on_edge?([_, _]), do: true
  defp on_edge?([_, _, _]), do: true
  defp on_edge?(_), do: false

  # Below each light comes its only neighbour without a place. Below the last row there is none.
  defp rows_below(row, neighbours, placed) do
    {below, placed} =
      Enum.map_reduce(row, placed, fn light, placed ->
        next = Enum.find(neighbours[light], &(&1 not in placed))
        {next, MapSet.put(placed, next)}
      end)

    if nil in below, do: [], else: [below | rows_below(below, neighbours, placed)]
  end

  # No light is placed twice and each is wired to the one above. If those in a row are wired too, all wires of a
  # grid are there, so with the right number of wires there is no other, nor a light left over.
  defp grid?([top | _] = rows, wires, neighbours) do
    side = length(top)

    length(rows) == side and length(wires) == wires_of_grid(side) and
      Enum.all?(rows, fn row ->
        row |> Enum.zip(tl(row)) |> Enum.all?(fn {light, next} -> next in neighbours[light] end)
      end)
  end

  defp wires_of_grid(side), do: 2 * side * (side - 1)

  defp untangle(input, lay_out) do
    case parse(input) do
      {:ok, []} -> {:error, :no_answer}
      {:ok, wires} -> lay_out.(wires, neighbours(wires))
      error -> error
    end
  end

  defp neighbours(wires) do
    Enum.reduce(wires, %{}, fn {a, b}, neighbours ->
      neighbours
      |> Map.update(a, [b], &[b | &1])
      |> Map.update(b, [a], &[a | &1])
    end)
  end

  # Sorted, so that the layout does not start wherever the map does.
  defp corners(neighbours), do: Enum.sort(for {light, [_, _]} <- neighbours, do: light)

  defp middle(rows) do
    side = length(rows)
    half = div(side, 2)
    if rem(side, 2) == 1, do: {:ok, rows |> Enum.at(half) |> Enum.at(half)}, else: {:error, :no_answer}
  end

  # Anchors on one line fit two orientations, which may still agree on the wanted light.
  defp locate(rows, anchors, wanted) do
    lights = [wanted | Map.keys(anchors)]
    places = places(rows, lights)

    with true <- Enum.all?(lights, &is_map_key(places, &1)),
         spots =
           for(turn <- turns(), [shift] <- [shifts(anchors, places, turn)], do: add(turn.(places[wanted]), shift)),
         [{x, y}] <- Enum.uniq(spots) do
      {:ok, "#{x},#{y}"}
    else
      _ -> {:error, :no_answer}
    end
  end

  defp places(rows, lights) do
    for {row, y} <- Enum.with_index(rows), {light, x} <- Enum.with_index(row), light in lights, into: %{} do
      {light, {x, y}}
    end
  end

  # The shifts that the anchors need after a turn. The turn fits if it is the same for all.
  defp shifts(anchors, places, turn) do
    for {light, {x, y}} <- anchors, {turned_x, turned_y} = turn.(places[light]), uniq: true do
      {x - turned_x, y - turned_y}
    end
  end

  defp add({x, y}, {shift_x, shift_y}), do: {x + shift_x, y + shift_y}

  # The four quarter turns, then each of them flipped.
  defp turns do
    [
      fn {x, y} -> {x, y} end,
      fn {x, y} -> {-y, x} end,
      fn {x, y} -> {-x, -y} end,
      fn {x, y} -> {y, -x} end,
      fn {x, y} -> {-x, y} end,
      fn {x, y} -> {y, x} end,
      fn {x, y} -> {x, -y} end,
      fn {x, y} -> {-y, -x} end
    ]
  end

  # Every wire once, as `{smaller ID, larger ID}`, in the order of the input.
  defp parse(input) do
    with {:ok, wires} <- Result.map(Text.words(input), &parse_line/1), do: {:ok, wires |> Enum.concat() |> Enum.uniq()}
  end

  defp parse_line(line) do
    with [light, others] <- :binary.split(line, "-", [:global]),
         {:ok, light} <- Text.to_number(light) do
      others
      |> :binary.split(",", [:global])
      |> Result.map(fn other -> with {:ok, other} <- Text.to_number(other), do: wire(light, other) end)
    else
      _ -> {:error, :malformed}
    end
  end

  defp wire(light, light), do: {:error, :malformed}
  defp wire(a, b), do: {:ok, {min(a, b), max(a, b)}}
end
