defmodule Aoc.Day07Test do
  use ExUnit.Case, async: true

  import Aoc.Assertions

  alias Aoc.{Data, Day07}

  @chain 20_000

  setup_all do
    %{parts: [part_one, part_two]} = day = Day07.day()
    %{day: day, part_one: part_one, part_two: part_two}
  end

  test "examples", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, Data.example(7), "10185,13797")
    assert_error(part_two, Data.example(7), :no_answer)
    assert_answer(part_one, Data.example(7, 2), "9,5")
    assert_answer(part_two, Data.example(7, 2), "10,7")
  end

  test "statements read backwards", %{part_two: part_two} do
    assert_answer(part_two, "A is at 5,5\nA is +2,-3 from X", "3,8")
    assert_answer(part_two, "A is at 5,5\nB is at 1,2\nA is between B and X", "9,8")
  end

  test "cycles", %{part_two: part_two} do
    ends = "A is at 0,0\nB is at 9,-3\n"
    # X and Y divide the way from A to B into thirds.
    cycle = "X is between A and Y\nY is between X and B\n"
    assert_answer(part_two, ends <> cycle, "3,-1")
    assert_error(part_two, "A is at 0,0\nB is at 1,0\n" <> cycle, :no_answer)
    assert_error(part_two, "X is +1,1 from Y\nY is -1,-1 from X", :no_answer)
  end

  test "a location twice in one statement", %{part_two: part_two} do
    assert_answer(part_two, "A is at 4,5\nX is between X and A", "4,5")
    assert_answer(part_two, "A is at 4,5\nA is between X and X", "4,5")
    assert_error(part_two, "X is between X and X", :no_answer)
    assert_error(part_two, "X is 0,0 from X", :no_answer)
    assert_error(part_two, "X is at 1,1\nX is 0,1 from X", :malformed)
  end

  test "a point between grid points is exact on the way, but no answer", %{part_two: part_two} do
    half = "A is at 0,0\nB is at 1,-1\nM is between A and B\n"
    assert_answer(part_two, half <> "M is between A and X", "1,-1")
    assert_error(part_two, half <> "X is +1,+1 from M", :no_answer)
    # Only one of the two coordinates is whole.
    assert_error(part_two, "A is at 0,0\nB is at 1,2\nX is between A and B", :no_answer)
    assert_error(part_two, "A is at 0,0\nB is at 2,1\nX is between A and B", :no_answer)
  end

  test "a wanted location that is missing or not determined", %{day: day, part_two: part_two} do
    for input <- ["", " \r\n\n", "A is at 1,2"], do: assert_error(day, input, :no_answer)
    assert_error(part_two, "X is +1,1 from A", :no_answer)
    assert_error(part_two, "A is at 1,2\nX is between A and B", :no_answer)
  end

  test "the rest of the system need not be determined", %{part_two: part_two} do
    assert_answer(part_two, "B is +1,1 from A\nX is at 1,2\nD is between A and C", "1,2")
    assert_answer(part_two, "P is at 0,0\nX is 3,4 from P\nC is 1,1 from F", "3,4")
  end

  test "repeated statements may agree, but not contradict each other", %{part_two: part_two} do
    assert_answer(part_two, "X is at 1,2\nX is at +1,02\nA is at 0,0\nX is 1,2 from A", "1,2")
    assert_error(part_two, "X is at 1,2\nX is at 1,3", :malformed)
    assert_error(part_two, "X is at 1,2\nX is at 2,2", :malformed)
    assert_error(part_two, "A is at 0,0\nB is at 1,0\nX is between A and B\nX is at 7,7", :malformed)
  end

  test "a contradiction far from the wanted location", %{day: day} do
    lie = "A is 1,1 from B\nB is 1,1 from C\nA is 2,3 from C\n"
    assert_error(day, "X is at 1,2\nSHOVEL is at 1,2\n" <> lie, :malformed)
    assert_error(day, lie, :malformed)
  end

  test "blanks and signs", %{part_two: part_two} do
    assert_answer(part_two, "\r\n  A\tis at +1,-0 \r\n\r\nX  is -5,007 from A", "-4,7")
  end

  test "malformed also where there would be no answer", %{day: day} do
    lines =
      ["X", "X is", "X is at", "X is at 1", "X is at 1,2,3", "X is at 1, 2", "X is at ,", "X is at 1,"] ++
        ["X is at 1.5,2", "X is at 1,2 now", "x is at 1,2", "X1 is at 1,2", "É is at 1,2", <<255, " is at 1,2">>] ++
        ["X is 1,2 from a", "X is 1 from A", "X is 1,2 of A", "X are at 1,2"] ++
        ["X is between A", "X is between A and", "X is between A and b", "X is between A or B"]

    for line <- lines do
      assert_error(day, line, :malformed)
      assert_error(day, "X is at 1,2\nSHOVEL is at 1,2\n#{line}", :malformed)
    end
  end

  test "numbers far beyond 64 bits", %{part_two: part_two} do
    huge = Integer.pow(10, 40)
    assert_answer(part_two, "A is at #{huge},#{-huge}\nX is 1,1 from A", "#{huge + 1},#{1 - huge}")

    # Every location is twice as far from Z as the one before, then every one half as far.
    doubling = for i <- 1..200, do: "#{name(i)} is between Z and #{name(i + 1)}\n"
    ends = "Z is at 0,0\n#{name(1)} is at 1,-3\nX is 0,0 from #{name(201)}\n"
    power = Integer.pow(2, 200)
    assert_answer(part_two, [doubling, ends] |> IO.iodata_to_binary(), "#{power},#{-3 * power}")

    halving = for i <- 1..200, do: "#{name(i + 1)} is between Z and #{name(i)}\n"
    assert_error(part_two, IO.iodata_to_binary([halving, ends]), :no_answer)
  end

  test "the naive version refuses too many statements" do
    input = "X is at 1,2\nA is at 1,2\nX is at 1,2"
    assert Day07.part_two_naive(input, 2) == {:error, :unsupported}
    assert Day07.part_two_naive(input, 3) == {:ok, "1,2"}
  end

  describe "long chains stay linear" do
    # A quadratic solver would need minutes.
    @describetag timeout: 10_000

    setup do
      :rand.seed(:exsss, 1)
      links = for i <- 1..@chain, do: "#{name(i)} is +1,-2 from #{name(i - 1)}"
      %{links: links, start: "#{name(0)} is at 0,0", finish: "X is 0,0 from #{name(@chain)}"}
    end

    test "in any order", %{part_two: part_two, links: links, start: start, finish: finish} do
      for lines <- [
            [start | links] ++ [finish],
            [finish | Enum.reverse(links)] ++ [start],
            links ++ [start, finish],
            Enum.shuffle([start, finish | links])
          ],
          do: assert_chain(part_two, lines, "#{@chain},#{-2 * @chain}")
    end

    test "with names in falling order", %{part_two: part_two, start: start} do
      # The pivot is chosen by name, so the direction of the names matters too.
      links = for i <- 1..@chain, do: "#{name(i - 1)} is +1,-2 from #{name(i)}"
      finish = "X is 0,0 from #{name(@chain)}"

      for lines <- [
            links ++ [start, finish],
            [finish, start | Enum.reverse(links)],
            Enum.shuffle([start, finish | links])
          ],
          do: assert_chain(part_two, lines, "#{-@chain},#{2 * @chain}")
    end

    test "with a true statement about its ends repeated", %{part_two: part_two, links: links} = context do
      ends = "#{name(@chain)} is #{@chain},#{-2 * @chain} from #{name(0)}"
      lines = links ++ List.duplicate(ends, @chain) ++ [context.start, context.finish]
      assert_chain(part_two, lines, "#{@chain},#{-2 * @chain}")
    end
  end

  # Few statements per location leave many undetermined. More than 32 locations, as a smaller map
  # happens to iterate in ascending order.
  test "random statements about places that exist", %{day: day, part_two: part_two} do
    :rand.seed(:exsss, 1)

    outcomes =
      for _ <- 1..100 do
        count = 39 + :rand.uniform(41)
        names = ["X", "SHOVEL" | Enum.map(1..count, &name/1)]
        # A small grid, so that many places lie halfway between two others.
        places = Map.new(names, &{&1, {7 * :rand.uniform(5), -3 * :rand.uniform(5)}})
        lines = for _ <- 1..(div(count, 2) + :rand.uniform(count)), do: true_statement(names, places)
        input = Enum.join(lines, "\n")
        assert_agreement(day, input)
        assert_agreement(day, input <> "\n#{Enum.random(names)} is 1,0 from #{Enum.random(names)}")

        {x, y} = places["X"]
        outcome = part_two.reference.(input)
        assert outcome in [{:ok, "#{x},#{y}"}, {:error, :no_answer}]
        elem(outcome, 0)
      end

    # Both outcomes must be common, or the test shows little.
    assert %{ok: ok, error: error} = Enum.frequencies(outcomes)
    assert ok > 20 and error > 20
  end

  test "accepted answers", %{day: day} do
    assert_accepted_answers(day)
  end

  defp assert_chain(part, lines, answer),
    do: assert_answer(part, Enum.join(lines, "\n"), answer, naive_may_refuse: true)

  # A midpoint where a third place lies halfway, else an offset, and now and then a fixed point.
  defp true_statement(names, places) do
    [a, b, c] = for _ <- 1..3, do: Enum.random(names)
    {{ax, ay}, {bx, by}} = {places[a], places[b]}
    halfway = Enum.filter(names, &(places[&1] |> twice() == {ax + bx, ay + by}))
    {cx, cy} = places[c]

    cond do
      :rand.uniform(20) == 1 -> "#{a} is at #{ax},#{ay}"
      halfway != [] -> "#{Enum.random(halfway)} is between #{a} and #{b}"
      :rand.uniform(3) == 1 -> "#{a} is #{ax - cx},#{ay - cy} from #{c}"
      true -> true_statement(names, places)
    end
  end

  defp twice({x, y}), do: {2 * x, 2 * y}

  # Four letters, so never X or SHOVEL, in ascending order.
  defp name(i) do
    for power <- [17_576, 676, 26, 1], into: "", do: <<?A + rem(div(i, power), 26)>>
  end
end
