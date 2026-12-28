defmodule Aoc.Day02Test do
  use ExUnit.Case, async: true

  import Aoc.Assertions

  alias Aoc.{Data, Day02}

  setup_all do
    %{parts: [part_one, part_two]} = day = Day02.day()
    %{day: day, part_one: part_one, part_two: part_two}
  end

  test "examples of part one", %{part_one: part_one} do
    assert_answer(part_one, Data.example(2), 16)

    for {program, distance} <- [{"roygbv", 11}, {"vbgyor", 30}, {"vvvvvv", 35}],
        do: assert_answer(part_one, program, distance)
  end

  test "examples of part two", %{part_two: part_two} do
    assert_answer(part_two, Data.example(2, 2), 32)

    for {program, distance} <- [{"vrvbvg", 33}, {"groovyyoyo", 55}, {"roygbvroygbvroygbv", 103}],
        do: assert_answer(part_two, program, distance)
  end

  test "a single instruction", %{day: day} do
    for {program, distance} <- [{"r", 6}, {"o", 1}, {"y", 2}, {"g", 3}, {"b", 4}, {"v", 5}],
        do: assert_answer(day, program, distance)
  end

  test "nothing but red takes a lap each time", %{day: day} do
    assert_answer(day, "rrrr", 24)
  end

  test "an empty program travels nowhere", %{day: day} do
    for input <- ["", "\n", " \t\r\n\f"], do: assert_answer(day, input, 0)
  end

  test "whitespace around and inside the program", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, "\r\n o b\tb\r\nv\f\nb ", 16)
    assert_answer(part_two, "\r\n r y\tb\r\nr\f\ny b ", 32)
  end

  test "any other byte is malformed", %{day: day} do
    # The last three: a no-break space, r with a combining accent, invalid UTF-8.
    for text <- ["x", "R", "0", ",", "\v", <<0>>, "\u00A0", "r\u0301", <<255>>] do
      assert_error(day, text, :malformed)
      assert_error(day, "ro#{text}y\n", :malformed)
    end
  end

  test "the naive part two refuses a long program" do
    assert Day02.part_two_naive("ryb\n", 3) == {:ok, 6 + 4 + 4}
    assert Day02.part_two_naive("rybr", 3) == {:error, :unsupported}
    assert Day02.part_two_naive("rybx", 3) == {:error, :malformed}
  end

  test "a program too long for the naive part two", %{part_two: part_two} do
    assert_answer(part_two, String.duplicate("vo", 100_000), 6 * 200_000 - 5, naive_may_refuse: true)
  end

  test "every program of up to five instructions", %{day: day} do
    for length <- 0..5, program <- programs(length), do: assert_agreement(day, program)
  end

  test "random programs over some of the colours", %{day: day} do
    :rand.seed(:exsss, 1)

    for _ <- 1..500 do
      colors = Enum.take_random(~c"roygbv", :rand.uniform(6))
      program = for _ <- 1..:rand.uniform(100), do: Enum.random(colors)
      assert_agreement(day, List.to_string(program))
    end
  end

  test "accepted answers", %{day: day} do
    assert_accepted_answers(day)
  end

  defp programs(0), do: [""]
  defp programs(length), do: for(program <- programs(length - 1), color <- ~c"roygbv", do: <<color, program::binary>>)
end
