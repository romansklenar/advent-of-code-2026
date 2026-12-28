defmodule Aoc.Day01 do
  @moduledoc """
  Day 1: the product of the three most, and of the three least, common IDs of a list.

  Of equally common IDs the smaller one ranks first in both parts.
  """

  alias Aoc.{Day, Part, Result, Text}

  def day do
    %Day{
      number: 1,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1},
        %Part{naive: &part_two_naive/1, reference: &part_two/1}
      ]
    }
  end

  @spec part_one_naive(String.t()) :: Aoc.result(integer())
  def part_one_naive(input), do: solve_naive(input, &most_common/1)

  @spec part_two_naive(String.t()) :: Aoc.result(integer())
  def part_two_naive(input), do: solve_naive(input, &least_common/1)

  # Goes through the whole list again for every distinct ID, then sorts them all.
  defp solve_naive(input, rank) do
    with {:ok, ids} <- parse(input) do
      ids
      |> Enum.uniq()
      |> Enum.map(fn id -> rank.({id, Enum.count(ids, &(&1 == id))}) end)
      |> Enum.sort()
      |> Enum.take(3)
      |> product()
    end
  end

  @spec part_one(String.t()) :: Aoc.result(integer())
  def part_one(input), do: solve(input, &most_common/1)

  @spec part_two(String.t()) :: Aoc.result(integer())
  def part_two(input), do: solve(input, &least_common/1)

  defp solve(input, rank) do
    with {:ok, ids} <- parse(input) do
      ids
      |> Enum.frequencies()
      |> Enum.reduce([], &keep_three(rank.(&1), &2))
      |> product()
    end
  end

  # `best` holds the first three ranks so far, in order.
  defp keep_three(rank, [_, _, third] = best) when rank > third, do: best
  defp keep_three(rank, best), do: [rank | best] |> Enum.sort() |> Enum.take(3)

  # Ranks sort ascending. The ID breaks ties, so the order of the map does not matter.
  defp most_common({id, count}), do: {-count, id}
  defp least_common({id, count}), do: {count, id}

  defp product([{_, a}, {_, b}, {_, c}]), do: {:ok, a * b * c}
  defp product(_fewer), do: {:error, :no_answer}

  defp parse(input), do: Result.map(Text.words(input), &Text.to_number/1)
end
