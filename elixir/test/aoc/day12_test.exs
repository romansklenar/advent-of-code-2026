defmodule Aoc.Day12Test do
  use ExUnit.Case, async: true

  import Aoc.Assertions

  alias Aoc.{Data, Day12, Part}

  @open ["#.#", "...", "#.#"]
  @closed ["###", "###", "###"]
  # Crossed from west to east only.
  @corridor ["###", "...", "###"]

  setup_all do
    %{day: Day12.day()}
  end

  # The part with another number of expansions.
  defp expanded(expansions) do
    %Part{
      naive: &Day12.part_one_naive(&1, expansions),
      reference: &Day12.part_one(&1, expansions),
      best: &Day12.Best.part_one(&1, expansions)
    }
  end

  defp schematic(rooms) do
    Enum.map_join(rooms, "\n", fn {name, recursive, mundane} ->
      ["Room \"#{name}\":", "", recursive, "", mundane, ""] |> List.flatten() |> Enum.join("\n")
    end)
  end

  # A straight way through the middle of every map.
  defp straight(size) do
    middle = div(size, 2)
    line = fn row, on, off -> String.duplicate(if(row == middle, do: on, else: off), size) end
    rows = 0..(size - 1)

    schematic([
      {"T", Enum.map(rows, &line.(&1, "T", "c")), Enum.map(rows, &line.(&1, ".", "#"))},
      {"c", Enum.map(rows, &line.(&1, "c", "c")), Enum.map(rows, &line.(&1, "#", "#"))}
    ])
  end

  test "example", %{day: day} do
    assert_answer(day, Data.example(12), 19_472_200, naive_may_refuse: true)
    assert_answer(expanded(0), Data.example(12), 40)
  end

  test "example with one and two expansions" do
    for expansions <- 1..2, do: assert_agreement(expanded(expansions), Data.example(12))
  end

  test "the naive version refuses a map that is too large", %{day: %{parts: [part]}} do
    assert part.naive.(Data.example(12)) == {:error, :unsupported}
  end

  test "rooms of a single cell", %{day: day} do
    assert_answer(day, schematic([{"T", "T", "."}]), 0)
    assert_error(day, schematic([{"T", "T", "#"}]), :no_answer)
  end

  test "a straight way, also longer than 64 bits can count", %{day: day} do
    for expansions <- 0..3, do: assert_answer(expanded(expansions), straight(3), Integer.pow(3, expansions + 2) - 1)
    assert_answer(day, straight(5), Integer.pow(5, 10) - 1, naive_may_refuse: true)
    assert_answer(expanded(100), straight(3), Integer.pow(3, 102) - 1, naive_may_refuse: true)
  end

  test "no way across", %{day: day} do
    assert_error(day, schematic([{"T", ["TTT", "TTT", "TTT"], @closed}]), :no_answer, naive_may_refuse: true)

    input = schematic([{"T", ["ccc", "TcT", "ccc"], @corridor}, {"c", ["ccc", "ccc", "ccc"], @closed}])
    assert_error(expanded(0), input, :no_answer)
  end

  test "an opening off the middle that leads to another one" do
    # Along the top row of a room, and through a map of rooms that are open to all sides.
    for input <- [
          schematic([{"T", ["TTT", "TTT", "TTT"], ["...", "...", "###"]}]),
          schematic([{"T", ["TTT", "TTT", "TTT"], @open}])
        ],
        expansions <- 0..1 do
      assert {:ok, _} = Day12.part_one_naive(input, expansions)
      assert {:error, :unsupported} = Day12.part_one(input, expansions)
      assert {:error, :unsupported} = Day12.Best.part_one(input, expansions)
    end
  end

  test "an opening off the middle does not matter in a dead end or in a room that T does not contain" do
    closed_row = "#####"
    dead_ends = ["#.#.#", "#.###", ".....", "#####", "###.#"]
    names = ["ccccc", "ccccc", "TTTTT", "ccccc", "ccccc"]
    closed = {"c", List.duplicate("ccccc", 5), List.duplicate(closed_row, 5)}

    # Here one of the openings reaches the corridor, so also the doors in the west and in the east.
    assert {:error, :unsupported} = Day12.part_one(schematic([{"T", names, dead_ends}, closed]), 0)

    input = schematic([{"T", names, List.replace_at(dead_ends, 1, closed_row)}, closed])
    for expansions <- 0..1, do: assert_answer(expanded(expansions), input, Integer.pow(5, expansions + 2) - 1)

    unused = schematic([{"u", ["uuu", "uuu", "uuu"], ["...", "...", "..."]}])
    assert_answer(expanded(1), straight(3) <> "\n" <> unused, 26)
  end

  test "blank lines, indentation and \\r\\n do not matter" do
    lines = String.split(Data.example(12), "\n")
    assert_answer(expanded(0), Enum.join(lines, "\r\n"), 40)
    assert_answer(expanded(0), "\n \n" <> Enum.map_join(lines, "\n\n", &" #{&1}\t"), 40)
    assert_answer(expanded(0), lines |> Enum.reject(&(&1 == "")) |> Enum.join("\n"), 40)
  end

  test "no rooms", %{day: day} do
    for input <- ["", " \r\n\n"], do: assert_error(day, input, :no_answer)
  end

  test "malformed", %{day: day} do
    names = ["TTT", "TTT", "TTT"]
    good = schematic([{"T", names, @open}])

    for input <- [
          "x",
          "x\n" <> good,
          good <> "\n" <> good,
          good <> "\nRoom \"a\":\n",
          schematic([{"a", ["aaa", "aaa", "aaa"], @open}]),
          schematic([{"T", ["TTT", "TaT", "TTT"], @open}]),
          schematic([{"T", names, ["#.#", ".x.", "#.#"]}]),
          schematic([{"T", names, ["#.#", ". .", "#.#"]}]),
          schematic([{"T", names, ["#.#", "...", "#."]}]),
          schematic([{"T", names, ["#.#", "..."]}]),
          schematic([{"T", ["TT", "TT"], ["..", ".."]}]),
          schematic([{"T", names, @open}, {"a", ["a"], ["."]}]),
          String.replace(good, "Room", "room"),
          String.replace(good, "\"T\"", "T"),
          String.replace(good, "\"T\"", "\"TT\""),
          String.replace(good, ":", ""),
          good <> <<255>>
        ] do
      assert_error(day, input, :malformed)
    end
  end

  test "random schematics: an answer is never wrong" do
    :rand.seed(:exsss, 1)

    outcomes =
      for {size, expansions, count} <- [{3, 0, 300}, {3, 1, 200}, {3, 2, 60}, {5, 0, 200}, {5, 1, 30}],
          _ <- 1..count do
        # With more openings, as otherwise hardly any larger map can be crossed.
        open = if expansions == 0, do: 0.8, else: 0.95
        input = random_schematic(size, ~w(T a b c d), open)
        outcome = Day12.part_one(input, expansions)
        assert Day12.Best.part_one(input, expansions) == outcome
        if outcome != {:error, :unsupported}, do: assert(Day12.part_one_naive(input, expansions) == outcome)
        if match?({:ok, _}, outcome), do: :answer, else: elem(outcome, 1)
      end

    assert %{answer: answers, no_answer: blocked, unsupported: refused} = Enum.frequencies(outcomes)
    assert Enum.min([answers, blocked, refused]) > 50
  end

  # Up to 32 keys a map happens to iterate in ascending order.
  test "random schematics of more than 32 rooms" do
    :rand.seed(:exsss, 1)
    names = Enum.map([?T | Enum.to_list(?a..?z) ++ Enum.to_list(?0..?9)], &<<&1>>)

    outcomes =
      for _ <- 1..60 do
        input = random_schematic(7, names, 0.95)
        outcome = Day12.part_one(input, 0)
        assert Day12.Best.part_one(input, 0) == outcome
        if outcome != {:error, :unsupported}, do: assert(Day12.part_one_naive(input, 0) == outcome)
        elem(outcome, 0)
      end

    assert Enum.count(outcomes, &(&1 == :ok)) > 10
  end

  test "real input without expansions" do
    if input = Data.input(12) do
      naive = Day12.part_one_naive(input, 0)
      assert match?({:ok, _}, naive)
      # Not `==` in an assertion, as a failure would print the answer.
      if Day12.part_one(input, 0) != naive or Day12.Best.part_one(input, 0) != naive, do: flunk("the versions disagree")
    end
  end

  test "accepted answer", %{day: day} do
    assert_accepted_answers(day)
  end

  # Mostly inside the model: walls and the closed room `#` on the border, except in the middle of a side.
  defp random_schematic(size, names, open) do
    middle = div(size, 2)
    border? = fn row, column -> row in [0, size - 1] or column in [0, size - 1] end
    leaky = if :rand.uniform(4) == 1, do: 0.2, else: 0.0

    diagram = fn off_middle, inside ->
      for row <- 0..(size - 1) do
        for column <- 0..(size - 1), into: "" do
          if border?.(row, column) and middle not in [row, column] and :rand.uniform() >= leaky,
            do: off_middle,
            else: inside.()
        end
      end
    end

    rooms =
      for name <- names do
        {name, diagram.("#", fn -> Enum.random(names) end),
         diagram.("#", fn -> if :rand.uniform() < open, do: ".", else: "#" end)}
      end

    closed = List.duplicate(String.duplicate("#", size), size)
    schematic([{"#", closed, closed} | rooms])
  end
end
