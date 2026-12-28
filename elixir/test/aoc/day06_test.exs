defmodule Aoc.Day06Test do
  use ExUnit.Case, async: true

  import Aoc.Assertions

  alias Aoc.{Data, Day06, Part}

  # The anchors of the puzzle's example, whose grid is drawn as 4 9 2 / 1 6 5 / 3 8 7.
  @example_anchors %{1 => {11, 20}, 2 => {10, 22}, 3 => {12, 20}}
  # The anchors of the real input.
  @anchors %{1 => {47, 30}, 2 => {29, 59}, 3 => {56, 35}}

  setup_all do
    %{parts: [part_one, part_two]} = day = Day06.day()
    %{day: day, part_one: part_one, part_two: part_two}
  end

  test "example", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, Data.example(6), 6)
    assert_answer(locating(7, @example_anchors), Data.example(6), "12,22")
    # It has no light 2026.
    assert_error(part_two, Data.example(6), :no_answer)
  end

  test "every light of the example" do
    rows = [[4, 9, 2], [1, 6, 5], [3, 8, 7]]

    for {row, column} <- Enum.with_index(rows), {light, y} <- Enum.with_index(row) do
      assert_answer(locating(light, @example_anchors), Data.example(6), "#{10 + column},#{20 + y}")
    end
  end

  test "the puzzle's own anchors, on made-up grids", %{part_two: part_two} do
    :rand.seed(:exsss, 1)

    for side <- [30, 33, 36], _ <- 1..8 do
      # The anchors span 28 columns and 30 rows, with {29, 30} at their corner.
      left = 29 - Enum.random(0..(side - 28))
      bottom = 30 - Enum.random(0..(side - 30))
      points = for x <- left..(left + side - 1), y <- bottom..(bottom + side - 1), do: {x, y}
      wanted = Enum.random(points -- Map.values(@anchors))
      named = Map.new([{wanted, 2026} | Enum.map(@anchors, fn {light, point} -> {point, light} end)])
      others = Enum.shuffle(3_000..9_000)
      lights = points |> Enum.zip(others) |> Map.new() |> Map.merge(named)
      {x, y} = wanted

      assert_answer(part_two, lights |> wires() |> shuffled_text(), "#{x},#{y}")
    end
  end

  test "random grids whose middle and points are known", %{part_one: part_one} do
    :rand.seed(:exsss, 1)

    for _ <- 1..150 do
      side = Enum.random(2..9)
      lights = random_grid(side)
      input = lights |> wires() |> shuffled_text()

      if rem(side, 2) == 1,
        do: assert_answer(part_one, input, lights[{div(side, 2), div(side, 2)}]),
        else: assert_error(part_one, input, :no_answer)

      # Three corners fix the orientation.
      points = Map.new(lights, fn {point, light} -> {light, point} end)
      turn = Enum.random(turns())
      {shift_x, shift_y} = {:rand.uniform(200) - 100, :rand.uniform(200) - 100}

      final = fn light ->
        {x, y} = turn.(points[light])
        {x + shift_x, y + shift_y}
      end

      anchors = Map.new([{0, 0}, {0, side - 1}, {side - 1, 0}], &{lights[&1], final.(lights[&1])})
      wanted = Enum.random(Map.values(lights))
      {x, y} = final.(wanted)
      assert_answer(locating(wanted, anchors), input, "#{x},#{y}")
    end
  end

  test "anchors on one line have an answer only for lights on that line" do
    # 1 2 3 / 4 5 6 / 7 8 9
    input = grid_text(3)

    for anchors <- [%{1 => {5, 5}, 3 => {7, 5}}, %{1 => {5, 5}, 2 => {6, 5}, 3 => {7, 5}}] do
      assert_answer(locating(2, anchors), input, "6,5")
      assert_answer(locating(3, anchors), input, "7,5")
      assert_error(locating(5, anchors), input, :no_answer)
      assert_error(locating(8, anchors), input, :no_answer)
    end

    # On a diagonal too.
    diagonal = %{1 => {0, 0}, 5 => {1, 1}, 9 => {2, 2}}
    assert_answer(locating(9, diagonal), input, "2,2")
    assert_error(locating(3, diagonal), input, :no_answer)
    # One anchor alone fits all eight orientations.
    assert_answer(locating(5, %{5 => {-3, 4}}), input, "-3,4")
    assert_error(locating(1, %{5 => {-3, 4}}), input, :no_answer)
  end

  test "anchors that fit no orientation, and missing lights" do
    input = grid_text(3)

    for anchors <- [
          # scaled, tilted, on one point, bent
          %{1 => {0, 0}, 3 => {4, 0}, 7 => {0, 4}},
          %{1 => {0, 0}, 2 => {1, 1}, 4 => {-1, 1}},
          %{1 => {0, 0}, 2 => {0, 0}, 3 => {0, 0}},
          %{1 => {0, 0}, 2 => {1, 0}, 3 => {1, 1}},
          # a light that is not there
          %{1 => {0, 0}, 2 => {1, 0}, 10 => {2, 0}}
        ] do
      assert_error(locating(5, anchors), input, :no_answer)
    end

    assert_error(locating(10, %{1 => {0, 0}, 2 => {1, 0}, 4 => {0, 1}}), input, :no_answer)
  end

  test "very large coordinates and IDs", %{part_one: part_one} do
    huge = Integer.pow(10, 40)
    input = 3 |> grid(&(&1 + huge)) |> wires() |> shuffled_text()
    assert_answer(part_one, input, huge + 5)
    anchors = %{(huge + 1) => {huge, 0}, (huge + 2) => {huge + 1, 0}, (huge + 4) => {huge, -1}}
    assert_answer(locating(huge + 9, anchors), input, "#{huge + 2},-2")
    assert_error(part_one, "1-" <> String.duplicate("7", 50_000), :malformed)
  end

  test "no wires, and grids without a middle", %{day: day, part_one: part_one} do
    for input <- ["", " \r\n\n"], do: assert_error(day, input, :no_answer)
    for side <- [2, 4, 6], do: assert_error(part_one, grid_text(side), :no_answer)
  end

  test "repeated wires, signs, leading zeros and any blanks", %{part_one: part_one} do
    input = Data.example(6)
    assert_answer(part_one, input <> "\n" <> input, 6)
    backwards = for {a, b} <- wires(grid(3)), do: "#{b}-#{a},#{a}\r\n\r\n"
    assert_answer(part_one, grid_text(3) <> "\n" <> Enum.join(backwards), 5)
    assert_answer(part_one, "\t+1-02,+4 2-3,5\r\n3-6 4-5,7\0 5-6,8 6-9 7-8 8-9  ", 5)
  end

  test "malformed lines", %{day: day} do
    lines = ["7", "7-", "-7", "-", "7--8", "-7-8", "7-8,", "7-,8", "7-8,,9", "7-8-9", "x-8", "7-x", "7-8x", "7x-8"]
    more = ["7:8", "7-+", "+-8", "7-++8", "7-1_0", "7,8", "7-8\u00A0", <<?7, ?-, 255>>, "7-7", "7-8,+7"]

    for line <- lines ++ more do
      assert_error(day, line, :malformed)
      assert_error(day, "#{line}\n#{grid_text(3)}", :malformed)
      assert_error(day, "#{grid_text(3)}\n#{line}", :malformed)
    end
  end

  test "a grid with one wire missing, too many or in a wrong place", %{day: day} do
    for side <- 2..4 do
      wires = wires(grid(side))
      others = for(a <- 1..(side * side), b <- 1..(side * side), a < b, do: {a, b}) -- wires

      for wire <- wires, do: assert_error(day, text(wires -- [wire]), :malformed)
      for other <- others, do: assert_error(day, text([other | wires]), :malformed)
      for wire <- wires, other <- others, do: assert_error(day, text([other | wires -- [wire]]), :malformed)
      # A light too many.
      assert_error(day, text([{1, 100} | wires]), :malformed)
    end
  end

  test "shapes that are nearly a grid", %{day: day} do
    shapes = [
      line: for(a <- 1..8, do: {a, a + 1}),
      long_line: for(a <- 1..20_000, do: {a, a + 1}),
      single_wire: [{1, 2}],
      ring: [{1, 9} | for(a <- 1..8, do: {a, a + 1})],
      star: for(a <- 2..9, do: {1, a}),
      large_star: for(a <- 2..20_000, do: {1, a}),
      two_by_three: rectangle(2, 3),
      two_by_eight: rectangle(2, 8),
      four_by_nine: rectangle(4, 9),
      cylinder: wires(grid(4)) ++ for(row <- 0..3, do: {4 * row + 1, 4 * row + 4}),
      torus: wires(grid(4)) ++ for(k <- 0..3, wire <- [{4 * k + 1, 4 * k + 4}, {k + 1, k + 13}], do: wire),
      moebius: wires(grid(4)) ++ for(row <- 0..3, do: {4 * row + 1, 16 - 4 * row}),
      two_grids: wires(grid(3)) ++ wires(grid(3, &(&1 + 100))),
      grid_and_ring: wires(grid(3)) ++ [{101, 102}, {102, 103}, {103, 104}, {101, 104}],
      two_folded_grids: half_turn_of_a_grid(4, 0) ++ half_turn_of_a_grid(4, 100)
    ]

    for {_name, wires} <- shapes, do: assert_error(day, text(wires), :malformed)
    # The star again, on one line.
    assert_error(day, "1-" <> Enum.map_join(2..50_000, ",", &to_string/1), :malformed)
  end

  test "random wirings, some of them grids with a few wires moved", %{day: day} do
    :rand.seed(:exsss, 1)

    for _ <- 1..1_000 do
      wires = for _ <- 1..:rand.uniform(14), do: {:rand.uniform(9), :rand.uniform(9)}
      assert_agreement(day, text(wires))
      assert_agreement(locating(1, %{2 => {0, 0}, 3 => {0, 1}}), text(wires))
    end

    for _ <- 1..200 do
      side = Enum.random(6..8)
      [{a, b}, {c, d} | wires] = side |> random_grid() |> wires() |> Enum.shuffle()
      # Every light keeps its number of wires.
      assert_agreement(day, shuffled_text([{a, d}, {c, b} | wires]))
    end
  end

  # The versions share the parser, so this mainly shows that nothing raises.
  test "random bytes", %{day: day} do
    :rand.seed(:exsss, 1)

    for _ <- 1..5_000 do
      bytes = for _ <- 1..:rand.uniform(12), into: "", do: <<Enum.random(~c"1122334-----,,+x \n")>>
      assert_agreement(day, bytes)
      # A square of four lights, so that what is allowed gives another kind of error than what is not.
      assert_agreement(day, "1-2,3\n4-2,3\n" <> bytes)
    end
  end

  test "accepted answers", %{day: day} do
    assert_accepted_answers(day)
  end

  # Part two for other anchors and another wanted light.
  defp locating(wanted, anchors) do
    %Part{
      naive: &Day06.part_two_naive(&1, anchors, wanted),
      reference: &Day06.part_two(&1, anchors, wanted)
    }
  end

  # A grid is a map from a point to a light, numbered row by row from 1.
  defp grid(side, id \\ & &1), do: grid(side, side, id)

  defp grid(rows, columns, id),
    do: for(y <- 1..rows, x <- 1..columns, into: %{}, do: {{x, y}, id.((y - 1) * columns + x)})

  defp rectangle(rows, columns), do: wires(grid(rows, columns, & &1))
  defp grid_text(side), do: text(wires(grid(side)))

  defp random_grid(side) do
    ids = Enum.take_random(1..10_000, side * side)
    points = for x <- 0..(side - 1), y <- 0..(side - 1), do: {x, y}
    Map.new(Enum.zip(points, ids))
  end

  # Opposite lights of a grid made one: apart from the middle, every light has the wires it would have in the grid.
  defp half_turn_of_a_grid(side, offset) do
    last = side * side + 1
    for({a, b} <- wires(grid(side)), do: {min(a, last - a) + offset, min(b, last - b) + offset}) |> Enum.uniq()
  end

  defp wires(lights) do
    for {{x, y}, light} <- Enum.sort(lights), next <- [{x + 1, y}, {x, y + 1}], other = lights[next], do: {light, other}
  end

  defp turns do
    for {a, b} <- [{1, 1}, {1, -1}, {-1, 1}, {-1, -1}], swap? <- [false, true] do
      fn {x, y} -> if swap?, do: {a * y, b * x}, else: {a * x, b * y} end
    end
  end

  defp text(wires), do: Enum.map_join(wires, "\n", fn {a, b} -> "#{a}-#{b}" end)

  # Each wire from a random end, the wires of a light on one line.
  defp shuffled_text(wires) do
    wires
    |> Enum.map(fn {a, b} -> if :rand.uniform(2) == 1, do: {a, b}, else: {b, a} end)
    |> Enum.shuffle()
    |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
    |> Enum.shuffle()
    |> Enum.map_join("\n", fn {light, others} -> "#{light}-#{Enum.join(others, ",")}" end)
  end
end
