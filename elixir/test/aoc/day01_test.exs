defmodule Aoc.Day01Test do
  use ExUnit.Case, async: true

  import Aoc.Assertions

  alias Aoc.{Data, Day01}

  setup_all do
    %{parts: [part_one, part_two]} = day = Day01.day()
    %{day: day, part_one: part_one, part_two: part_two}
  end

  test "example", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, Data.example(1), 186_276)
    assert_answer(part_two, Data.example(1), 193_050)
  end

  test "of equally common IDs the smaller ranks first", %{day: day, part_one: part_one, part_two: part_two} do
    assert_answer(day, "7 5 3 2", 2 * 3 * 5)
    # A tie for the third place only.
    assert_answer(part_one, "9 9 9 8 8 7 5", 9 * 8 * 5)
    assert_answer(part_two, "9 8 8 7 7 7 5 5 5", 9 * 8 * 5)
  end

  test "fewer than three distinct IDs", %{day: day} do
    for input <- ["", " \r\n\n", "5", "5 6 5 6"], do: assert_error(day, input, :no_answer)
  end

  test "one ID may be written in several ways", %{day: day} do
    assert_error(day, "7 +7 07", :no_answer)
    assert_answer(day, "7 +7 07 -7 -07 1 1", -49)
  end

  test "any blanks between the IDs", %{day: day} do
    assert_answer(day, "\r\n 2\t3\r\n\r\n5 ", 30)
  end

  test "zero, negative and very large IDs", %{day: day} do
    assert_answer(day, "0 -2 3", 0)
    assert_answer(day, "-1 -2 -3", -6)
    huge = Integer.pow(10, 40)
    assert_answer(day, "#{huge} #{huge + 1} -1", -huge * (huge + 1))
  end

  test "malformed also where there would be no answer", %{day: day} do
    for word <- ["x", "7x", "1.5", "1,2", "-", <<255>>] do
      assert_error(day, "1 2 3 #{word}", :malformed)
      assert_error(day, word, :malformed)
    end
  end

  test "random lists of few different IDs, so with many ties", %{day: day} do
    :rand.seed(:exsss, 1)

    for _ <- 1..1_000 do
      ids = for _ <- 1..:rand.uniform(40), do: :rand.uniform(12) - 4
      assert_agreement(day, Enum.join(ids, "\n"))
    end
  end

  # Up to 32 keys a map happens to iterate in ascending order, which would hide a missing tie-break.
  test "random lists of more than 32 distinct IDs", %{day: day} do
    :rand.seed(:exsss, 1)

    for _ <- 1..50 do
      ids = for _ <- 1..300, do: :rand.uniform(150)
      assert_agreement(day, Enum.join(ids, " "))
    end
  end

  test "accepted answers", %{day: day} do
    assert_accepted_answers(day)
  end
end
