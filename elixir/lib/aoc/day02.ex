defmodule Aoc.Day02 do
  @moduledoc """
  Day 2: how far a robot travels along waypoints that repeat six colours, with its program as written
  (part one) and reordered so that every move is the furthest one possible (part two).

  Waypoints and colours are numbers: the robot starts at waypoint 0, and waypoint `p` has the colour
  `rem(p, 6)`, so red is 0 and violet 5.
  """

  alias Aoc.{Day, Part, Result}

  def day do
    %Day{
      number: 2,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1},
        %Part{naive: &part_two_naive/1, reference: &part_two/1, example: 2}
      ]
    }
  end

  @lap 6
  @red 0

  # Not `Aoc.Text.words/1`: every port skips just these five on this day, and any other byte is malformed.
  @whitespace ~c" \t\n\r\f"

  # The naive part two takes quadratic time.
  @naive_limit 10_000

  @spec part_one_naive(String.t()) :: Aoc.result(non_neg_integer())
  def part_one_naive(input) do
    with {:ok, program} <- parse(input), do: {:ok, Enum.reduce(program, 0, &next_waypoint/2)}
  end

  @spec part_two_naive(String.t(), non_neg_integer()) :: Aoc.result(non_neg_integer())
  def part_two_naive(input, limit \\ @naive_limit) do
    with {:ok, program} <- parse(input),
         :ok <- Result.check(length(program) <= limit, :unsupported),
         do: {:ok, travel_furthest(program, 0)}
  end

  # Tries every remaining instruction before each move. Only equal colours lead to the same waypoint.
  defp travel_furthest([], position), do: position

  defp travel_furthest(program, position) do
    furthest = program |> Enum.map(&next_waypoint(&1, position)) |> Enum.max()
    program |> List.delete(rem(furthest, @lap)) |> travel_furthest(furthest)
  end

  # Walks from waypoint to waypoint until the colour matches.
  defp next_waypoint(colour, position) when rem(position + 1, @lap) == colour, do: position + 1
  defp next_waypoint(colour, position), do: next_waypoint(colour, position + 1)

  @spec part_one(String.t()) :: Aoc.result(non_neg_integer())
  def part_one(input) do
    with {:ok, program} <- parse(input) do
      {:ok, [@red | program] |> Enum.zip_with(program, &distance/2) |> Enum.sum()}
    end
  end

  # `rem` would be negative on every step back.
  defp distance(from, to), do: Integer.mod(to - from - 1, @lap) + 1

  # The robot uses up red, then steps back through violet, blue, green, yellow and orange, using up each
  # colour that is present. Every move is a lap less the colours it steps back, and together those lead
  # from red, seen as the end of the lap, back to the lowest other colour.
  @spec part_two(String.t()) :: Aoc.result(non_neg_integer())
  def part_two(input) do
    with {:ok, program} <- parse(input) do
      last = program |> Enum.reject(&(&1 == @red)) |> Enum.min(fn -> @lap end)
      {:ok, @lap * length(program) - (@lap - last)}
    end
  end

  defp parse(input) do
    Result.map(for(<<byte <- input>>, byte not in @whitespace, do: byte), &colour/1)
  end

  defp colour(?r), do: {:ok, @red}
  defp colour(?o), do: {:ok, 1}
  defp colour(?y), do: {:ok, 2}
  defp colour(?g), do: {:ok, 3}
  defp colour(?b), do: {:ok, 4}
  defp colour(?v), do: {:ok, 5}
  defp colour(_other), do: {:error, :malformed}
end
