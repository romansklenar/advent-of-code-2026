defmodule Aoc.Day11 do
  @moduledoc """
  Day 11: a program for a machine with one register, `acc`.

  Part one runs it on the item number. Part two counts the location IDs that it turns into the item number.
  """

  alias Aoc.{Day, Part, Result, Text}

  def day do
    %Day{
      number: 11,
      parts: [
        %Part{reference: &part_one/1},
        %Part{naive: &part_two_naive/1, reference: &part_two/1}
      ]
    }
  end

  @item 2026

  # The naive part two gives up beyond this many ranges, as every condition can double them.
  @max_ranges 200_000

  # Goes backwards from the item: which values does each line turn into those wanted after it? They are kept as
  # disjoint ranges `{first, last}`.
  @spec part_two_naive(String.t(), pos_integer()) :: Aoc.result(non_neg_integer())
  def part_two_naive(input, max_ranges \\ @max_ranges) do
    with {:ok, program} <- parse(input),
         {:ok, ranges} <- program |> Enum.reverse() |> Result.reduce([{@item, @item}], &undo(&1, &2, max_ranges)) do
      {:ok, Enum.sum_by(ranges, fn {first, last} -> last - first + 1 end)}
    end
  end

  defp undo(instruction, ranges, max_ranges) do
    earlier = ranges |> Enum.flat_map(&before(instruction, &1)) |> join()
    if length(earlier) <= max_ranges, do: {:ok, earlier}, else: {:error, :unsupported}
  end

  # The values the line changes into the range, and those of the range that it leaves alone.
  defp before({operation, condition}, range) do
    {run, _} = split_range(condition, invert(operation, range))
    {_, rest} = split_range(condition, range)
    run ++ rest
  end

  defp invert({:add, x}, {first, last}), do: {first - x, last - x}
  defp invert({:subtract_from, x}, {first, last}), do: {x - last, x - first}

  # The parts of a range where the line runs and where it does not, each a list of at most one range.
  defp split_range(:always, range), do: {[range], []}

  defp split_range({:below, limit}, {first, last}),
    do: {range(first, min(last, limit - 1)), range(max(first, limit), last)}

  defp split_range({:above, limit}, {first, last}),
    do: {range(max(first, limit + 1), last), range(first, min(last, limit))}

  defp range(first, last) when first <= last, do: [{first, last}]
  defp range(_first, _last), do: []

  # Joins ranges that touch, which keeps their number down.
  defp join(ranges) do
    ranges
    |> Enum.sort()
    |> Enum.reduce([], fn
      {first, last}, [{joined_first, joined_last} | joined] when first == joined_last + 1 ->
        [{joined_first, last} | joined]

      range, joined ->
        [range | joined]
    end)
  end

  @spec part_one(String.t()) :: Aoc.result(integer())
  def part_one(input) do
    with {:ok, program} <- parse(input), do: {:ok, Enum.reduce(program, @item, &run/2)}
  end

  defp run({operation, condition}, acc) do
    if holds?(condition, acc), do: calculate(operation, acc), else: acc
  end

  defp holds?(:always, _acc), do: true
  defp holds?({:below, limit}, acc), do: acc < limit
  defp holds?({:above, limit}, acc), do: acc > limit

  defp calculate({:add, x}, acc), do: acc + x
  defp calculate({:subtract_from, x}, acc), do: x - acc

  # Runs the program on all location IDs at once and follows only how many of them reach each value. That is a step
  # function, kept as an unsorted list of changes `{value, by}`: from `value` upwards, `by` more IDs.
  @spec part_two(String.t()) :: Aoc.result(non_neg_integer())
  def part_two(input) do
    with {:ok, program} <- parse(input) do
      reach = reach(program)

      changes = Enum.reduce(program, [{-reach, 1}, {reach + 1, -1}], &run_on_all/2)
      {:ok, sum_of_changes(for {value, _} = change <- changes, value <= @item, do: change)}
    end
  end

  # A line changes the distance from 0 by at most |X|, so no ID farther away than this can end at the item.
  defp reach(program), do: @item + Enum.sum_by(program, fn {{_, x}, _} -> abs(x) end)

  defp run_on_all({operation, condition}, changes) do
    {run, rest} = split_changes(condition, changes)
    Enum.map(run, &move(operation, &1)) ++ rest
  end

  defp move({:add, x}, {value, by}), do: {value + x, by}
  # A mirror turns a rise at `value` into a drop just above the image of `value`.
  defp move({:subtract_from, x}, {value, by}), do: {x - value + 1, -by}

  # The function where the line runs and where it does not, each 0 elsewhere.
  defp split_changes(:always, changes), do: {changes, []}
  defp split_changes({:below, limit}, changes), do: cut(changes, limit)

  defp split_changes({:above, limit}, changes) do
    {below, above} = cut(changes, limit + 1)
    {above, below}
  end

  # Both parts must return to 0 at the cut, which takes one more change in each.
  defp cut(changes, limit) do
    {below, above} = Enum.split_with(changes, fn {value, _} -> value < limit end)

    case sum_of_changes(below) do
      0 -> {below, above}
      count -> {[{limit, -count} | below], [{limit, count} | above]}
    end
  end

  defp sum_of_changes(changes), do: Enum.sum_by(changes, fn {_, by} -> by end)

  # An instruction is `{operation, condition}`.
  defp parse(input), do: input |> Text.lines_of_words() |> Result.map(&parse_line/1)

  defp parse_line(["acc", "=", "acc", "+", x | condition]), do: parse_line(:add, x, condition)
  defp parse_line(["acc", "=", x, "-", "acc" | condition]), do: parse_line(:subtract_from, x, condition)
  defp parse_line(_), do: {:error, :malformed}

  defp parse_line(operator, x, condition) do
    with {:ok, x} <- Text.to_number(x),
         {:ok, condition} <- parse_condition(condition),
         do: {:ok, {{operator, x}, condition}}
  end

  defp parse_condition([]), do: {:ok, :always}
  defp parse_condition(["if", "acc", "<", limit]), do: parse_limit(:below, limit)
  defp parse_condition(["if", "acc", ">", limit]), do: parse_limit(:above, limit)
  defp parse_condition(_), do: {:error, :malformed}

  defp parse_limit(side, limit) do
    with {:ok, limit} <- Text.to_number(limit), do: {:ok, {side, limit}}
  end
end
