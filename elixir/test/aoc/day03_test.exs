defmodule Aoc.Day03Test do
  use ExUnit.Case, async: true

  import Aoc.Assertions

  alias Aoc.{Data, Day03}

  setup_all do
    %{parts: [part_one, part_two]} = day = Day03.day()
    %{day: day, part_one: part_one, part_two: part_two}
  end

  test "example", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, Data.example(3), 5)
    # And the one whose corners are the middles of the sides.
    assert_answer(part_two, Data.example(3), 6)
  end

  test "tilted squares, in both mirror images", %{part_one: part_one, part_two: part_two} do
    for map <- [".#..\n...#\n#...\n..#.", "..#.\n#...\n...#\n.#..", ".#.\n#.#\n.#."] do
      assert_answer(part_one, map, 0)
      assert_answer(part_two, map, 1)
    end
  end

  test "other shapes are no squares", %{day: day} do
    rectangle = "#..#\n....\n#..#"
    parallelogram = "##.\n.##"
    rhombus = "..#..\n#...#\n..#.."
    three_corners = "#.#\n...\n#.."
    for map <- [rectangle, parallelogram, rhombus, three_corners], do: assert_answer(day, map, 0)
  end

  test "squares that would reach over an edge of the map", %{day: day} do
    # Upright ones over the bottom, tilted ones over the left edge and the bottom.
    for map <- ["##", "#.#\n...", "#..\n.#.", ".#\n..\n#.", "#\n#\n#", "####"], do: assert_answer(day, map, 0)
  end

  test "maps full of trees", %{part_one: part_one, part_two: part_two} do
    for {height, width} <- [{1, 1}, {1, 9}, {9, 1}, {2, 2}, {3, 8}, {8, 3}, {10, 10}] do
      map = String.duplicate(String.duplicate("#", width) <> "\n", height)
      boxes = for size <- 1..(min(height, width) - 1)//1, do: {size, (height - size) * (width - size)}

      assert_answer(part_one, map, Enum.sum(for {_, count} <- boxes, do: count))
      # A box holds as many squares as its side is long.
      assert_answer(part_two, map, Enum.sum(for {size, count} <- boxes, do: size * count))
    end
  end

  test "no trees", %{day: day} do
    for map <- [".", "...\n...", ".\n."], do: assert_answer(day, map, 0)
  end

  test "no map", %{day: day} do
    for input <- ["", "\n", " \r\n\n"], do: assert_error(day, input, :no_answer)
  end

  test "rows are words: blanks around them and blank lines do not count", %{day: day} do
    assert_answer(day, "\r\n  ##\t\r\n\r\n## \r\n\n", 1)
    assert_answer(day, "## ##", 1)
  end

  test "malformed maps", %{day: day} do
    for map <- ["##\n#", "#\n##", "##\n##\n#", "##\n#x", "x", "#O\n##", "##\n#\u00A0", <<?#, 255>>] do
      assert_error(day, map, :malformed)
    end
  end

  test "a ragged map with a huge bounding box", %{day: day} do
    assert_error(day, String.duplicate("#\n", 100_000) <> String.duplicate("#", 100_000), :malformed)
  end

  test "random maps", %{day: day} do
    :rand.seed(:exsss, 1)
    for _ <- 1..500, do: assert_agreement(day, random_map(:rand.uniform(12), :rand.uniform(12)))
  end

  # Always more than 32 rows, up to which a map happens to iterate in ascending order.
  test "random larger maps", %{day: day} do
    :rand.seed(:exsss, 1)
    for _ <- 1..5, do: assert_agreement(day, random_map(32 + :rand.uniform(8), 25 + :rand.uniform(20)))
  end

  test "accepted answers", %{day: day} do
    assert_accepted_answers(day)
  end

  defp random_map(height, width) do
    density = :rand.uniform()

    Enum.map_join(1..height, "\n", fn _ ->
      for _ <- 1..width, into: "", do: if(:rand.uniform() < density, do: "#", else: ".")
    end)
  end
end
