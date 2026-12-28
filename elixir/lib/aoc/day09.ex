defmodule Aoc.Day09 do
  @moduledoc """
  Day 9: repair the traces of a board, each of which joins exactly two of its four neighbours.

  Part one deduces what follows from the neighbours alone; in part two all traces form one circuit.
  A tile is `{row, column}` from the top left; only traces are kept, so an obstruction is a missing key.
  """

  alias Aoc.{Day, Part, Result}

  def day do
    %Day{
      number: 9,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1, best: &Aoc.Day09.Best.part_one/1, example: 3},
        %Part{naive: &part_two_naive/1, reference: &part_two/1, best: &Aoc.Day09.Best.part_two/1, example: 3}
      ]
    }
  end

  # The sides a shape joins, in the order of the atoms, and its base print time.
  @shapes %{
    ?| => {[:down, :up], 2},
    ?- => {[:left, :right], 3},
    ?F => {[:down, :right], 5},
    ?7 => {[:down, :left], 7},
    ?L => {[:right, :up], 11},
    ?J => {[:left, :up], 13}
  }
  @print_times Map.new(Map.values(@shapes))
  @all_shapes Map.keys(@print_times)
  @all_sides [:up, :right, :down, :left]

  # An empty 6 x 6 board takes the naive part two about half a second; the time grows exponentially.
  @naive_traces 36

  # Half a second of search, or less.
  @search_steps 500_000

  @doc "Crosses out the shapes that fit no shape of a neighbour, over the whole board, until nothing changes."
  @spec part_one_naive(String.t()) :: Aoc.result(integer())
  def part_one_naive(input) do
    with {:ok, traces} <- parse(input) do
      shapes = traces |> Map.new(fn {tile, given} -> {tile, possible_shapes(given)} end) |> sweep()

      if Enum.any?(shapes, &match?({_, []}, &1)),
        do: {:error, :no_answer},
        else: {:ok, print_time(for {tile, [shape]} <- shapes, do: {tile, shape})}
    end
  end

  defp possible_shapes(nil), do: @all_shapes
  defp possible_shapes(given), do: [given]

  defp sweep(shapes) do
    fewer =
      Map.new(shapes, fn {tile, possible} ->
        {tile, Enum.filter(possible, fn shape -> Enum.all?(@all_sides, &fits?(shapes, tile, shape, &1)) end)}
      end)

    if fewer == shapes, do: shapes, else: sweep(fewer)
  end

  # Can the neighbour on this side agree on whether the two are joined? An obstruction joins nothing.
  defp fits?(shapes, tile, shape, side) do
    shapes
    |> Map.get(neighbour(tile, side), [[]])
    |> Enum.any?(&(opposite(side) in &1 == side in shape))
  end

  @doc "Draws the traces in every way that fits together, then looks for the drawings that are one circuit."
  @spec part_two_naive(String.t()) :: Aoc.result(integer())
  def part_two_naive(input) do
    with {:ok, traces} <- parse(input),
         :ok <- check_size(traces) do
      case Enum.filter(drawings(traces, Map.new(traces), %{}), &one_circuit?/1) do
        [drawing] -> {:ok, print_time(drawing)}
        _none_or_several -> {:error, :no_answer}
      end
    end
  end

  defp check_size(traces), do: if(length(traces) <= @naive_traces, do: :ok, else: {:error, :unsupported})

  # From the top left: the tiles above and to the left are drawn already, those below and to the right are not.
  defp drawings([], _board, drawn), do: [drawn]

  defp drawings([{tile, given} | traces], board, drawn) do
    for shape <- possible_shapes(given),
        Enum.all?([:up, :left], fn side ->
          side in shape == opposite(side) in Map.get(drawn, neighbour(tile, side), [])
        end),
        Enum.all?([:down, :right], &(&1 not in shape or is_map_key(board, neighbour(tile, &1)))),
        drawing <- drawings(traces, board, Map.put(drawn, tile, shape)),
        do: drawing
  end

  defp one_circuit?(drawing) when drawing == %{}, do: false

  defp one_circuit?(drawing) do
    {start, [side, _]} = Enum.min(drawing)
    circuit_length(drawing, start, neighbour(start, side), side, 1) == map_size(drawing)
  end

  defp circuit_length(_drawing, start, start, _side, length), do: length

  defp circuit_length(drawing, start, tile, entered_by, length) do
    [side] = List.delete(drawing[tile], opposite(entered_by))
    circuit_length(drawing, start, neighbour(tile, side), side, length + 1)
  end

  # The board of the reference is a map:
  #
  #   * `sides`: for each trace the sides that are joined for certain, and those still open
  #   * `ends`: for each end of a path of joined traces the other end; a trace that is missing is its own path.
  #     In the middle of a path the entry is out of date and never used. nil in part one, which allows any circuit
  #   * `to_join`: how many joins the circuit still needs

  @spec part_one(String.t()) :: Aoc.result(integer())
  def part_one(input) do
    with {:ok, traces} <- parse(input),
         {:ok, board} <- deduce(traces, nil),
         do: {:ok, print_time(known_shapes(board))}
  end

  @spec part_two(String.t(), non_neg_integer()) :: Aoc.result(integer())
  def part_two(input, search_steps \\ @search_steps) do
    with {:ok, traces} <- parse(input),
         :ok <- check_colours(traces),
         {:ok, board} <- deduce(traces, %{}),
         open = for({tile, _} <- traces, not match?({_, []}, board.sides[tile]), do: tile),
         {:ok, board} <- search([{board, open}], nil, search_steps),
         do: {:ok, print_time(known_shapes(board))}
  end

  # Every step of a circuit changes the colour of the chessboard, so it visits both equally often.
  defp check_colours(traces) do
    {black, white} = Enum.split_with(traces, fn {{row, column}, _} -> rem(row + column, 2) == 0 end)
    if traces != [] and length(black) == length(white), do: :ok, else: {:error, :no_answer}
  end

  defp known_shapes(board), do: for({tile, {[_, _] = joined, _}} <- board.sides, do: {tile, Enum.sort(joined)})

  defp deduce(traces, ends) do
    tiles = Map.new(traces)

    sides =
      Map.new(tiles, fn {tile, _} ->
        {tile, {[], Enum.filter(@all_sides, &is_map_key(tiles, neighbour(tile, &1)))}}
      end)

    given = for {tile, [_, _] = shape} <- traces, side <- shape, do: {tile, side}
    board = %{sides: sides, ends: ends, to_join: map_size(sides)}

    with {:ok, {board, _}} <- Result.reduce(given, {board, []}, fn {tile, side}, acc -> join(acc, tile, side) end),
         {:ok, board, _} <- settle(board, Enum.map(traces, &elem(&1, 0)), 0) do
      {:ok, board}
    else
      _contradiction -> {:error, :no_answer}
    end
  end

  # Looks at each tile on the stack, and again at those whose sides that decides. Also counts them.
  defp settle(board, [], steps), do: {:ok, board, steps}

  defp settle(board, [tile | stack], steps) do
    acc = {board, stack}

    decided =
      case board.sides[tile] do
        {[_, _], open} -> Result.reduce(open, acc, &cut(&2, tile, &1))
        {[_], [side]} -> join(acc, tile, side)
        {[], [side, other]} -> with {:ok, acc} <- join(acc, tile, side), do: join(acc, tile, other)
        {[_], [_, _ | _]} -> {:ok, acc}
        {[], [_, _, _ | _]} -> {:ok, acc}
        _three_joined_or_too_few_left -> {:error, :no_answer}
      end

    case decided do
      {:ok, {board, stack}} -> settle(board, stack, steps + 1)
      {:error, _} -> {:contradiction, steps + 1}
    end
  end

  # `cut` and `join` decide one side and put the neighbour on the stack.
  defp cut({board, stack}, tile, side) do
    next = neighbour(tile, side)

    sides =
      board.sides
      |> Map.update!(tile, fn {joined, open} -> {joined, List.delete(open, side)} end)
      |> Map.update!(next, fn {joined, open} -> {joined, List.delete(open, opposite(side))} end)

    {:ok, {%{board | sides: sides}, [next | stack]}}
  end

  defp join({board, stack} = acc, tile, side) do
    {joined, open} = board.sides[tile]

    cond do
      side in joined ->
        {:ok, acc}

      side in open ->
        next = neighbour(tile, side)
        back = opposite(side)

        sides =
          board.sides
          |> Map.put(tile, {[side | joined], List.delete(open, side)})
          |> Map.update!(next, fn {joined, open} -> {[back | joined], List.delete(open, back)} end)

        connect_paths({%{board | sides: sides}, [next | stack]}, tile, next)

      true ->
        {:error, :no_answer}
    end
  end

  # The two ends of a path must not join each other before the path holds every trace: as soon as they are
  # neighbours, the open side between them is cut.
  defp connect_paths({%{ends: nil}, _} = acc, _tile, _next), do: {:ok, acc}

  defp connect_paths({%{ends: ends, to_join: to_join} = board, stack}, tile, next) do
    first = Map.get(ends, tile, tile)
    last = Map.get(ends, next, next)
    board = %{board | ends: Map.merge(ends, %{first => last, last => first}), to_join: to_join - 1}
    between = Enum.find(elem(board.sides[first], 1), &(neighbour(first, &1) == last))

    if between && to_join > 2,
      do: cut({board, [first | stack]}, first, between),
      else: {:ok, {board, stack}}
  end

  # Where nothing follows, tries the first open side both ways. `todo` holds the boards to go on with, each with the
  # tiles that may have an open side. A second circuit ends the search: only a unique one is an answer.
  defp search([], nil, _steps), do: {:error, :no_answer}
  defp search([], circuit, _steps), do: {:ok, circuit}
  defp search([{circuit, []} | todo], nil, steps), do: search(todo, circuit, steps)
  defp search([{_circuit, []} | _], _another, _steps), do: {:error, :no_answer}
  defp search(_todo, _circuit, steps) when steps <= 0, do: {:error, :unsupported}

  defp search([{board, [tile | tiles]} | todo], circuit, steps) do
    case board.sides[tile] do
      {_, []} ->
        search([{board, tiles} | todo], circuit, steps - 1)

      {_, [side | _]} ->
        {boards, steps} = Enum.flat_map_reduce([&join/3, &cut/3], steps, &guess(&1, board, tile, side, &2))
        search(Enum.map(boards, &{&1, [tile | tiles]}) ++ todo, circuit, steps)
    end
  end

  # The board after this guess, or none if it leads to a contradiction.
  defp guess(decide, board, tile, side, steps) do
    with {:ok, {board, stack}} <- decide.({board, [tile]}, tile, side),
         {:ok, board, used} <- settle(board, stack, 0) do
      {[board], steps - used}
    else
      {:contradiction, used} -> {[], steps - used}
      {:error, _} -> {[], steps - 1}
    end
  end

  defp neighbour({row, column}, :up), do: {row - 1, column}
  defp neighbour({row, column}, :right), do: {row, column + 1}
  defp neighbour({row, column}, :down), do: {row + 1, column}
  defp neighbour({row, column}, :left), do: {row, column - 1}

  defp opposite(:up), do: :down
  defp opposite(:right), do: :left
  defp opposite(:down), do: :up
  defp opposite(:left), do: :right

  defp print_time(shapes) do
    Enum.sum_by(shapes, fn {{row, column}, shape} -> @print_times[shape] * (1 + row + 1000 * column) end)
  end

  # The traces from the top left, each with the sides that its shape joins, nil if it is damaged.
  # Empty lines around the board and `\r\n` are accepted, spaces are not.
  @doc false
  def parse(input) do
    rows =
      input
      |> :binary.split("\n", [:global])
      |> Enum.map(&String.trim_trailing(&1, "\r"))
      |> drop_empty()
      |> Enum.reverse()
      |> drop_empty()
      |> Enum.reverse()

    if Enum.all?(rows, &(byte_size(&1) == byte_size(hd(rows)))) do
      with {:ok, rows} <- Result.map(Enum.with_index(rows), &parse_row/1), do: {:ok, Enum.concat(rows)}
    else
      {:error, :malformed}
    end
  end

  defp drop_empty(rows), do: Enum.drop_while(rows, &(&1 == ""))

  defp parse_row({text, row}), do: parse_tiles(text, row, 0, [])

  defp parse_tiles(<<>>, _row, _column, traces), do: {:ok, Enum.reverse(traces)}
  defp parse_tiles(<<?#, rest::binary>>, row, column, traces), do: parse_tiles(rest, row, column + 1, traces)

  defp parse_tiles(<<?., rest::binary>>, row, column, traces),
    do: parse_tiles(rest, row, column + 1, [{{row, column}, nil} | traces])

  defp parse_tiles(<<tile, rest::binary>>, row, column, traces) do
    case @shapes do
      %{^tile => {shape, _}} -> parse_tiles(rest, row, column + 1, [{{row, column}, shape} | traces])
      _ -> {:error, :malformed}
    end
  end
end
