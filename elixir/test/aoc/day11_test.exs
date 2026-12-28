defmodule Aoc.Day11Test do
  use ExUnit.Case, async: true

  import Aoc.Assertions

  alias Aoc.{Data, Day11}

  @huge Integer.pow(10, 40)

  setup_all do
    %{parts: [part_one, part_two]} = day = Day11.day()
    %{day: day, part_one: part_one, part_two: part_two}
  end

  test "example", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, Data.example(11), 3545)
    assert_answer(part_two, Data.example(11), 40)
  end

  test "an empty program changes nothing", %{part_one: part_one, part_two: part_two} do
    for input <- ["", " \r\n\n"] do
      assert_answer(part_one, input, 2026)
      assert_answer(part_two, input, 1)
    end
  end

  test "part one: conditions are strict", %{part_one: part_one} do
    for {line, location} <- [
          {"acc = acc + -30", 1996},
          {"acc = 26 - acc", -2000},
          {"acc = acc + 1 if acc < 2026", 2026},
          {"acc = acc + 1 if acc < 2027", 2027},
          {"acc = acc + 1 if acc > 2026", 2026},
          {"acc = acc + 1 if acc > 2025", 2027},
          {"acc = 0 - acc if acc > 2025\nacc = acc + 5 if acc < -2025", -2021}
        ],
        do: assert_answer(part_one, line, location)
  end

  test "part two: lines with zero, one and two starts", %{part_two: part_two} do
    for {line, starts} <- [
          {"acc = acc + 1", 1},
          {"acc = 7 - acc", 1},
          {"acc = acc + 1 if acc < 2025", 1},
          {"acc = acc + 1 if acc < 2026", 2},
          {"acc = acc + 1 if acc < 2027", 1},
          {"acc = acc + 1 if acc > 2024", 1},
          {"acc = acc + 1 if acc > 2025", 0},
          {"acc = acc + 1 if acc > 2026", 1},
          {"acc = 0 - acc if acc < 0", 2},
          {"acc = 0 - acc if acc > 0", 0},
          {"acc = 4052 - acc if acc > 2026", 1}
        ],
        do: assert_answer(part_two, line, starts)
  end

  test "numbers far beyond 64 bits", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, "acc = acc + #{@huge}\nacc = #{3 * @huge} - acc if acc > #{@huge}", 2 * @huge - 2026)
    assert_answer(part_two, "acc = acc + #{@huge}\nacc = #{3 * @huge} - acc if acc > #{@huge}", 2)
    assert_answer(part_two, "acc = acc + #{@huge} if acc < 0", 2)
  end

  test "conditions that every start or no start fulfils", %{part_two: part_two} do
    for condition <- ["acc < #{@huge}", "acc > #{@huge}", "acc < -#{@huge}", "acc > -#{@huge}"],
        line <- ["acc = acc + 5", "acc = 5 - acc"],
        do: assert_answer(part_two, "#{line} if #{condition}", 1)
  end

  test "every line doubles the starts", %{part_two: part_two} do
    # The starts are a single range.
    assert_answer(part_two, doubling(100, 1), Integer.pow(2, 100))
    # They never touch.
    assert_answer(part_two, doubling(10, 2), 1024)
    assert_answer(part_two, doubling(100, 2), Integer.pow(2, 100), naive_may_refuse: true)
  end

  test "the naive version keeps to its limit of ranges" do
    assert Day11.part_two_naive(doubling(3, 2), 8) == {:ok, 8}
    assert Day11.part_two_naive(doubling(3, 2), 7) == {:error, :unsupported}
    assert Day11.part_two_naive(doubling(100, 2)) == {:error, :unsupported}
  end

  test "blanks, line ends and signs", %{part_one: part_one, part_two: part_two} do
    input = "\r\n  acc =\tacc + +4  \r\n\n acc = 10 - acc  if acc <  +2031"
    assert_answer(part_one, input, -2020)
    assert_answer(part_two, input, 1)
  end

  test "malformed lines, also after good ones", %{day: day} do
    for line <- [
          "x",
          "acc",
          "acc =",
          "acc = acc",
          "acc = acc +",
          "acc = acc + x",
          "acc = acc + 1.5",
          "acc = acc - 5",
          "acc = 5 + acc",
          "acc = 5 - 5",
          "acc = acc - acc",
          "acc = acc + 5 5",
          "acc = acc +5",
          "acc += 5",
          "acc = acc + 5 if",
          "acc = acc + 5 if acc <",
          "acc = acc + 5 if acc < y",
          "acc = acc + 5 if acc = 5",
          "acc = acc + 5 if acc <= 5",
          "acc = acc + 5 if 5 < acc",
          "acc = acc + 5 if acc < 5 6",
          "acc = acc + 5 acc = acc + 5",
          "ACC = acc + 5",
          <<"acc = acc + ", 255>>,
          "acc\u00A0= acc + 5"
        ] do
      assert_error(day, line, :malformed)
      assert_error(day, "acc = acc + 1\n#{line}\n", :malformed)
    end
  end

  test "random programs against running every start on a separate machine", %{part_two: part_two} do
    :rand.seed(:exsss, 1)

    answers =
      for _ <- 1..300 do
        # Small constants, moved so that the conditions lie near the item number.
        lines = for _ <- 1..:rand.uniform(6), do: random_line(12, 2026)
        starts = Enum.count(1700..2350, &(run(lines, &1) == 2026))
        assert_answer(part_two, text(lines), starts)
        starts
      end

    assert Enum.all?(0..4, &(&1 in answers))
  end

  test "long random programs", %{part_two: part_two} do
    :rand.seed(:exsss, 1)

    for size <- [30, 3000, @huge], _ <- 1..100 do
      lines = for _ <- 1..:rand.uniform(25), do: random_line(size, 0)
      assert_agreement(part_two, text(lines))
    end
  end

  test "accepted answers", %{day: day} do
    assert_accepted_answers(day)
  end

  # Turns 2^lines starts into 2026: 2026, 2026 - gap, 2026 - 2 * gap and so on.
  defp doubling(lines, gap) do
    Enum.map_join((lines - 1)..0//-1, "\n", fn line ->
      power = Integer.pow(2, line)
      "acc = acc + #{power * gap} if acc < #{2026 - (power - 1) * gap}"
    end)
  end

  # `{operator, x, comparison, limit}`. A mirror about `centre` keeps values near it.
  defp random_line(size, centre) do
    operator = Enum.random(["+", "-"])
    x = random(size) + if(operator == "-", do: 2 * centre, else: 0)
    {operator, x, Enum.random([nil, "<", ">"]), random(size) + centre}
  end

  defp random(size), do: :rand.uniform(2 * size + 1) - size - 1

  defp text(lines) do
    Enum.map_join(lines, "\n", fn {operator, x, comparison, limit} ->
      operation = if operator == "+", do: "acc = acc + #{x}", else: "acc = #{x} - acc"
      if comparison, do: "#{operation} if acc #{comparison} #{limit}", else: operation
    end)
  end

  # A machine of its own, so that a mistake shared by both versions shows.
  defp run(lines, start) do
    Enum.reduce(lines, start, fn {operator, x, comparison, limit}, acc ->
      cond do
        comparison == "<" and acc >= limit -> acc
        comparison == ">" and acc <= limit -> acc
        operator == "+" -> acc + x
        true -> x - acc
      end
    end)
  end
end
