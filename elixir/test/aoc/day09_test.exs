defmodule Aoc.Day09Test do
  use ExUnit.Case, async: true

  import Aoc.Assertions

  alias Aoc.{Data, Day09, Part}

  # Written again here, so that the random circuits do not depend on the tables of the solution.
  @tiles %{
    [:down, :up] => {"|", 2},
    [:left, :right] => {"-", 3},
    [:down, :right] => {"F", 5},
    [:down, :left] => {"7", 7},
    [:right, :up] => {"L", 11},
    [:left, :up] => {"J", 13}
  }

  setup_all do
    %{parts: [part_one, part_two]} = day = Day09.day()
    %{day: day, part_one: part_one, part_two: part_two}
  end

  test "examples", %{part_one: part_one, part_two: part_two} do
    for {example, one, two} <- [{0, 290_521, 662_985}, {2, 50_104, 50_104}, {3, 1_853_455, 2_663_193}] do
      input = Data.example(9, example)
      assert_answer(part_one, input, one)
      assert_answer(part_two, input, two, naive_may_refuse: example == 3)
      # They need no guess.
      assert Day09.part_two(input, 0) == {:ok, two}
    end
  end

  test "empty lines around the board and \\r\\n", %{part_one: part_one, part_two: part_two} do
    input = "\r\n\n" <> String.replace(Data.example(9), "\n", "\r\n") <> "\r\n\n"
    assert_answer(part_one, input, 290_521)
    assert_answer(part_two, input, 662_985)
  end

  test "a board without traces", %{part_one: part_one, part_two: part_two} do
    for input <- ["", "\n\r\n", "#", "##\n##\n"] do
      assert_answer(part_one, input, 0)
      assert_error(part_two, input, :no_answer)
    end
  end

  test "malformed boards", %{day: day} do
    for input <- ["..\n...", "...\n..", "..\n\n..", "..\n.x", ". .\n...", " ..\n ..", "\t", "F7\nL\0"],
        do: assert_error(day, input, :malformed)

    assert_error(day, <<"..\n.", 255>>, :malformed)

    # Also where the board is too large for the naive version, or contradicts itself.
    assert_error(day, empty(10, 10) <> "\n.........?", :malformed)
    assert_error(day, "-?", :malformed)
  end

  test "traces that contradict each other", %{day: day} do
    for input <- [".", "..", "...\n.#.\n..#", "-.\n..", "F7\nLL", "F-7\n|#|\nL-L", "F7\n.|", "#F\n..", "F7#\nLJ."],
        do: assert_error(day, input, :no_answer)
  end

  test "empty boards", %{part_one: part_one, part_two: part_two} do
    square = 5 * 1 + 7 * 1001 + 11 * 2 + 13 * 1002
    assert_answer(part_one, "..\n..", square)
    assert_answer(part_two, "..\n..", square)

    # Only the corners follow, and there are several circuits.
    assert_answer(part_one, empty(4, 4), 5 * 1 + 7 * 3001 + 11 * 4 + 13 * 3004)
    assert_error(part_two, empty(4, 4), :no_answer)
    assert_error(part_two, empty(6, 6), :no_answer)
    assert_error(part_two, empty(3, 3), :no_answer)
  end

  test "two circuits are not one", %{part_one: part_one, part_two: part_two} do
    for input <- ["F7F7\nLJLJ", "..#..\n..#.."], do: assert_error(part_two, input, :no_answer)
    assert_answer(part_one, "F7F7\nLJLJ", 5 * 2002 + 7 * (1001 + 3001) + 11 * 2004 + 13 * (1002 + 3002))
  end

  test "the colours of the chessboard rule out a circuit without a search" do
    for board <- [empty(9, 9), empty(201, 201), rooms(7, 10_001)], do: assert(Day09.part_two(board, 0) == no_answer())
    assert Day09.part_two(empty(4, 4), 0) == {:error, :unsupported}
  end

  # Each room has one trace too many of one colour, together they have none: only a search finds no circuit. The wall
  # must cost nothing.
  test "a search that takes too long", %{part_two: part_two} do
    for wall <- [0, 2, 10_000], do: assert_error(part_two, rooms(7, wall), rooms_error(wall), naive_may_refuse: true)
  end

  test "a deep search", %{part_two: part_two} do
    assert_error(part_two, empty(100, 100), :no_answer, naive_may_refuse: true)
  end

  test "random boards drawn from a circuit", %{day: day, part_two: part_two} do
    :rand.seed(:exsss, 1)

    for _ <- 1..150 do
      {board, time} = random_circuit(3, :rand.uniform(9))
      assert_agreement(day, board)
      assert Part.outcome(part_two.reference, board) in [{:ok, "#{time}"}, no_answer()]
    end
  end

  test "larger ones, a few of which need guesses to find their only circuit", context do
    %{part_one: part_one, part_two: part_two} = context
    :rand.seed(:exsss, 1)

    guessed =
      for _ <- 1..600 do
        {board, time} = random_circuit(6, 9 + :rand.uniform(27))
        assert_agreement(part_one, board)
        result = Day09.part_two(board)
        assert result in [{:ok, time}, no_answer()]
        assert part_two.best.(board) == result
        if Day09.part_two(board, 0) == {:error, :unsupported}, do: elem(result, 0)
      end

    assert Enum.count(guessed, &(&1 == :ok)) >= 3
    assert Enum.count(guessed, &(&1 == :error)) >= 100
  end

  test "random tiles, mostly without a circuit", %{day: day} do
    :rand.seed(:exsss, 1)

    for _ <- 1..3_000 do
      {rows, columns} = {:rand.uniform(5), :rand.uniform(5)}
      line = fn -> for _ <- 1..columns, into: "", do: <<Enum.random(~c"..............####|-F7LJ")>> end
      assert_agreement(day, Enum.map_join(1..rows, "\n", fn _ -> line.() end))
    end
  end

  test "accepted answers", %{day: day} do
    assert_accepted_answers(day)
  end

  defp no_answer, do: {:error, :no_answer}

  defp empty(rows, columns), do: Enum.map_join(1..rows, "\n", fn _ -> String.duplicate(".", columns) end)

  # Two empty square rooms with a wall between them.
  defp rooms(size, wall) do
    room = String.duplicate(".", size)
    Enum.map_join(1..size, "\n", fn _ -> room <> String.duplicate("#", wall) <> room end)
  end

  defp rooms_error(0), do: :no_answer
  defp rooms_error(_wall), do: :unsupported

  # The outline of a random tree of 2 x 2 blocks visits each of their tiles once. Returns the board with 40 to 100 % of
  # the traces damaged, and the print time of that circuit.
  defp random_circuit(size, blocks) do
    links = grow_tree(%{{0, 0} => []}, size, min(blocks, size * size))

    traces =
      for {{row, column}, linked} <- links,
          {down, vertical} <- [{0, :up}, {1, :down}],
          {right, horizontal} <- [{0, :left}, {1, :right}],
          into: %{} do
        # Out of the block where the tree goes on, else along the edge of the block.
        sides = [
          if(vertical in linked, do: vertical, else: opposite(horizontal)),
          if(horizontal in linked, do: horizontal, else: opposite(vertical))
        ]

        {{2 * row + down, 2 * column + right}, @tiles[Enum.sort(sides)]}
      end

    time = Enum.sum(for {{row, column}, {_, time}} <- traces, do: time * (1 + row + 1000 * column))
    damaged = 0.4 + 0.6 * :rand.uniform()

    board =
      Enum.map_join(0..(2 * size - 1), "\n", fn row ->
        for column <- 0..(2 * size - 1), into: "" do
          case traces do
            %{{^row, ^column} => {tile, _}} -> if(:rand.uniform() < damaged, do: ".", else: tile)
            _ -> "#"
          end
        end
      end)

    {board, time}
  end

  defp grow_tree(links, _size, blocks) when map_size(links) == blocks, do: links

  defp grow_tree(links, size, blocks) do
    {row, column} = block = links |> Map.keys() |> Enum.random()
    {side, down, right} = Enum.random([{:up, -1, 0}, {:down, 1, 0}, {:left, 0, -1}, {:right, 0, 1}])
    {next_row, next_column} = next = {row + down, column + right}

    if next_row in 0..(size - 1) and next_column in 0..(size - 1) and not is_map_key(links, next) do
      links |> Map.update!(block, &[side | &1]) |> Map.put(next, [opposite(side)]) |> grow_tree(size, blocks)
    else
      grow_tree(links, size, blocks)
    end
  end

  defp opposite(:up), do: :down
  defp opposite(:down), do: :up
  defp opposite(:left), do: :right
  defp opposite(:right), do: :left
end
