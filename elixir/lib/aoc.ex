defmodule Aoc do
  @moduledoc "The registry of the solved days, which `solve`, `bench` and the tests share."

  @modules %{
    1 => Aoc.Day01,
    2 => Aoc.Day02,
    3 => Aoc.Day03,
    4 => Aoc.Day04,
    5 => Aoc.Day05,
    6 => Aoc.Day06,
    7 => Aoc.Day07,
    8 => Aoc.Day08,
    9 => Aoc.Day09,
    10 => Aoc.Day10,
    11 => Aoc.Day11,
    12 => Aoc.Day12
  }

  @typedoc """
  Why a part has no result. A solution returns one of these; it never raises on an input.

    * `:no_answer`: the input is well-formed but has no answer (fewer than three distinct IDs on day 1)
    * `:malformed`: the input is not what the puzzle describes
    * `:unsupported`: a well-formed input this solution does not handle: a shape outside the day's
      model, or a search that would take too much time or memory. Not a large number, as integers are
      exact; only beyond a million digits the virtual machine gives up, which `Aoc.Part` turns into this error.
  """
  @type error_kind :: :no_answer | :malformed | :unsupported

  @type result(value) :: {:ok, value} | {:error, error_kind()}

  @spec day_numbers() :: [pos_integer()]
  def day_numbers, do: Enum.sort(Map.keys(@modules))

  @doc "The day with this number. Loads the code of that day only, which keeps a cold start short."
  @spec day(pos_integer()) :: Aoc.Day.t()
  def day(number), do: Map.fetch!(@modules, number).day()
end
