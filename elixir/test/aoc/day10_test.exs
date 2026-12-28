defmodule Aoc.Day10Test do
  use Aoc.DayCase, async: true, day: Aoc.Day10

  alias Aoc.{Data, Day10, Part}

  @directions [{-1, 0}, {1, 0}, {0, -1}, {0, 1}]

  test "example", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, Data.example(10), 28 * 36 * 48)
    assert_answer(part_two, Data.example(10), 21 * 16 * 34)
  end

  test "each region of the example", %{part_one: part_one, part_two: part_two} do
    regions = Data.example(10) |> String.split("\n\n", trim: true)

    for {region, one, two} <- Enum.zip([regions, [28, 36, 48], [21, 16, 34]]) do
      assert_answer(part_one, region, one)
      assert_answer(part_two, region, two)
    end
  end

  test "a broadcast moves every robot that is not blocked", %{part_one: part_one, part_two: part_two} do
    # They move as one.
    assert_both(part_one, part_two, "@.S#@.S", 4, 2)
    # The first waits at the crystal for the second.
    assert_both(part_one, part_two, "@S#@..S", 4, 3)
    # The first leaves its shelter before the second arrives, and needs the lower row to return alone.
    assert_both(part_one, part_two, "@S.#@.S\n#######", 3, {:error, :no_answer})
    assert_both(part_one, part_two, "@S.#@.S\n..#####", 3, 4)
  end

  test "robots that no broadcast shelters together", %{part_one: part_one, part_two: part_two} do
    assert_both(part_one, part_two, "S@#@S", 2, {:error, :no_answer})
    assert_both(part_one, part_two, "S@.#.@S", 2, {:error, :no_answer})
  end

  test "the nearest of several shelters, and compartments without a robot", %{day: day} do
    assert_answer(day, "S...@..S#..S#.", 3)
  end

  test "a region without robots needs no instruction", %{day: day} do
    for region <- ["...", "S", "###"] do
      assert_answer(day, region, 0)
      assert_answer(day, "@S\n\n" <> region, 0)
    end
  end

  test "no region, or a robot without a shelter", %{day: day} do
    for input <- ["", "\n\n", " \r\n\t\n", "@", "@.#S", "@S\n\n@", "S@#@.", "...\n\n@"],
        do: assert_error(day, input, :no_answer)
  end

  test "two robots in one compartment", %{day: day} do
    for input <- ["@@", "@S.S@", "@S\n\n.@\n@S", "@#S@@S", "@\n\n@@"], do: assert_error(day, input, :unsupported)
  end

  test "malformed also where there would be another error", %{day: day} do
    for bad <- ["x", "@S\n\n@ S", " @S", "@@\n\nS\0#", "@é", <<255>>, "@S\u00A0"],
        do: assert_error(day, bad, :malformed)
  end

  test "blanks at the end of a line and blank lines", %{day: day} do
    assert_answer(day, "\r\n\n@.S \t\r\n \r\n\n@S\r\n", 2)
    # Every byte up to the space is a blank.
    assert_answer(day, "@S\0\v\n\e\n@.S", 2)
  end

  test "rows of different lengths, without a border", %{day: day} do
    assert_answer(day, ".\n@\n....\n#.#S", 5)
    # One long row above many short ones.
    long = String.duplicate("#", 100_000) <> "\n" <> String.duplicate("#\n", 2_000) <> "@S"
    assert_answer(day, long, 1)
  end

  test "an answer beyond 64 bits", %{day: day} do
    regions = List.duplicate("@....S", 100)
    assert_answer(day, Enum.join(regions, "\n\n"), Integer.pow(5, 100))
  end

  test "positions beyond 64 bits", %{part_one: part_one, part_two: part_two} do
    input = Enum.join(List.duplicate("@...S", 40), "#")
    assert_answer(part_one, input, 160, naive_may_refuse: true)
    assert_answer(part_two, input, 4, naive_may_refuse: true)
  end

  test "the limits count the whole input, not each region" do
    # In part one 2 * 9 ways for a region; in part two 9 entries of a table and more for the search.
    region = "@.S#@.S"
    regions = Enum.join(List.duplicate(region, 10), "\n\n")

    for naive <- [&Day10.part_one_naive/2, &Day10.part_two_naive/2] do
      assert {:ok, _} = naive.(region, 18)
      assert naive.(region, 17) == {:error, :unsupported}
      assert {:ok, _} = naive.(regions, 180)
      assert naive.(regions, 179) == {:error, :unsupported}
    end

    for version <- [&Day10.part_two/2, &Day10.Best.part_two/2] do
      assert version.(region, 30) == {:ok, 2}
      assert version.(region, 8) == {:error, :unsupported}
      assert version.(regions, 30) == {:error, :unsupported}
      assert version.(regions, 300) == {:ok, 1024}
    end
  end

  test "the search itself stops at the limit" do
    # No table for the pair, so only the queued positions count.
    region = large_region()
    assert {:ok, _} = Day10.part_two(region)

    for version <- [&Day10.part_two/2, &Day10.Best.part_two/2] do
      assert version.(region, 1_000_000) == Day10.part_two(region)
      assert version.(region, 10) == {:error, :unsupported}
    end
  end

  test "what a queued position costs" do
    # As many positions as broadcasts. A long row has no tables for two robots, so one table for each robot.
    long = "@...S" <> String.duplicate(".", 65)
    # Three robots with 3 tiles each have 6 tables, three of them with 9 entries.
    for {region, robots, broadcasts, cost} <- [{long, 2, 4, 4 * 2}, {long, 3, 4, 4 * 3}, {"@.S", 3, 2, 2 * 6 + 3 * 9}],
        input = Enum.join(List.duplicate(region, robots), "#"),
        version <- [&Day10.part_two/2, &Day10.Best.part_two/2] do
      assert version.(input, cost) == {:ok, broadcasts}
      assert version.(input, cost - 1) == {:error, :unsupported}
    end
  end

  test "more robots than there can be tables for", %{part_two: part_two} do
    input = Enum.join(List.duplicate("@S", 3_000), "#")
    assert_error(part_two, input, :unsupported)
  end

  test "random regions", %{day: day, part_two: part_two} do
    solved =
      for _ <- 1..300 do
        input = Enum.map_join(1..:rand.uniform(2), "\n\n", fn _ -> region(:rand.uniform(3), 3, 4) end)
        assert_agreement(day, input)
        match?({:ok, _}, Part.outcome(part_two.reference, input))
      end

    assert Enum.count(solved, & &1) in 100..290
  end

  # Too large for a table for pairs, and far more than 32 positions.
  test "random regions of large compartments", %{part_two: part_two} do
    solved =
      for _ <- 1..20 do
        input = region(2, 13, 13)
        # Else the naive version would be left out.
        assert Day10.part_two_naive(input) != {:error, :unsupported}
        assert_agreement(part_two, input)
        match?({:ok, _}, Day10.part_two(input))
      end

    assert Enum.count(solved, & &1) in 10..19
  end

  test "random regions of many robots" do
    for _ <- 1..15 do
      input = region(8, 3, 4)
      assert Day10.part_two(input) == Day10.Best.part_two(input)
      assert Day10.part_two(input) != {:error, :unsupported}
    end
  end

  defp assert_both(part_one, part_two, input, one, two) do
    assert_answer(part_one, input, one)

    case two do
      {:error, kind} -> assert_error(part_two, input, kind)
      _ -> assert_answer(part_two, input, two)
    end
  end

  defp large_region do
    region(2, 12, 12)
  end

  # Compartments side by side, each a random maze. In most regions a random walk of all robots places
  # the shelters, so that they can be sheltered together.
  defp region(robots, height, width) do
    mazes = for _ <- 1..robots, do: maze(height, width)
    walk = for _ <- 1..60, do: Enum.random(@directions)
    walked? = :rand.uniform(4) > 1

    mazes
    |> Enum.map(fn maze ->
      shelter = if walked?, do: Enum.reduce(walk, {1, 1}, &step(&1, &2, maze)), else: Enum.random(maze)
      shelter = if shelter == {1, 1}, do: {1, 2}, else: shelter

      for row <- 1..height do
        for column <- 1..width, into: "" do
          cond do
            {row, column} == {1, 1} -> "@"
            {row, column} == shelter -> "S"
            {row, column} in maze -> "."
            true -> "#"
          end
        end
      end
    end)
    |> Enum.zip_with(&Enum.join(&1, "#"))
    |> Enum.join("\n")
  end

  defp maze(height, width) do
    for row <- 1..height,
        column <- 1..width,
        {row, column} in [{1, 1}, {1, 2}] or :rand.uniform(4) > 1,
        do: {row, column}
  end

  defp step({down, right}, {row, column} = tile, maze) do
    to = {row + down, column + right}
    if to in maze, do: to, else: tile
  end
end
