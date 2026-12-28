defmodule Aoc.Day08 do
  @moduledoc """
  Day 8: a password read from a string that grows by reversed copies of its own letters.

  Step N appends the N letters that begin at the Nth, in reverse order. Positions count from 1, as in the puzzle.
  """

  alias Aoc.{Day, Part, Result, Text}

  def day do
    %Day{
      number: 8,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1},
        %Part{naive: &part_two_naive/1, reference: &part_two/1}
      ]
    }
  end

  @part_two_shift 100_000_000_000_000

  # The password is held in memory. And as a letter takes a number of steps with the length of the start, each on
  # numbers of that length, the time grows with the square of it: these limits keep it to a few seconds.
  @max_length 2 ** 20
  @max_work 2 ** 28

  # The last position of a password that the naive part one reads.
  @naive_limit 2 ** 22

  @spec part_one_naive(String.t(), pos_integer()) :: Aoc.result(String.t())
  def part_one_naive(input, limit \\ @naive_limit) do
    with {:ok, seed, positions} <- parse(input, 0),
         :ok <- Result.check(positions.last <= limit, :unsupported),
         do: {:ok, read(grow(seed, positions.last), positions)}
  end

  # The string cannot be built as far as the password, but as far as the letters that were copied into it.
  @spec part_two_naive(String.t()) :: Aoc.result(String.t())
  def part_two_naive(input) do
    with {:ok, seed, positions} <- parse(input, @part_two_shift),
         :ok <- Result.check(positions.last <= 2 ** 47 and Range.size(positions) <= 64, :unsupported) do
      sources = Enum.map(positions, &walk_to_source(&1 - byte_size(seed), 1))
      {:ok, read(grow(seed, Enum.max(sources, fn -> 0 end)), sources)}
    end
  end

  defp grow(text, wanted, step \\ 1)
  defp grow(text, wanted, _step) when byte_size(text) >= wanted, do: text

  defp grow(text, wanted, step) do
    copied = text |> binary_part(step - 1, step) |> :binary.bin_to_list() |> Enum.reverse()
    grow(<<text::binary, :binary.list_to_bin(copied)::binary>>, wanted, step + 1)
  end

  defp read(text, positions), do: for(position <- positions, into: "", do: <<:binary.at(text, position - 1)>>)

  # Goes through the steps one by one; `nth` counts from the first letter of `step`.
  defp walk_to_source(nth, step) when nth > step, do: walk_to_source(nth - step, step + 1)
  defp walk_to_source(nth, step), do: source(nth, step)

  @spec part_one(String.t()) :: Aoc.result(String.t())
  def part_one(input), do: solve(input, 0)

  @spec part_two(String.t()) :: Aoc.result(String.t())
  def part_two(input), do: solve(input, @part_two_shift)

  defp solve(input, shift) do
    with {:ok, seed, positions} <- parse(input, shift) do
      {:ok, for(position <- positions, into: "", do: <<letter(seed, position)>>)}
    end
  end

  # A source lies at about twice the square root of the position, so a few jumps lead into the seed.
  defp letter(seed, position) when position <= byte_size(seed), do: :binary.at(seed, position - 1)

  defp letter(seed, position) do
    appended = position - byte_size(seed)
    step = find_step(appended, 1, appended)
    letter(seed, source(appended - appended_after(step - 1), step))
  end

  # The first step in low..high after which at least `appended` letters have been appended.
  defp find_step(_appended, step, step), do: step

  defp find_step(appended, low, high) do
    middle = div(low + high, 2)

    if appended_after(middle) >= appended,
      do: find_step(appended, low, middle),
      else: find_step(appended, middle + 1, high)
  end

  defp appended_after(step), do: div(step * (step + 1), 2)

  # Where `step` copied its nth letter from: it reads positions step..(2 * step - 1) backwards.
  defp source(nth, step), do: 2 * step - nth

  # The seed and the positions of the password. Sorting the lines allows them in any order.
  defp parse(input, shift) do
    with [["Password", "length:", length], ["Password", "start:", start], ["Seed:", seed]] <-
           Enum.sort(Text.lines_of_words(input)),
         true <- Text.all_bytes?(seed, &(&1 in ?a..?z or &1 in ?A..?Z)),
         {:ok, start} when start >= 1 <- Text.to_number(start),
         {:ok, length} when length >= 0 <- Text.to_number(length) do
      password(seed, start + shift, length)
    else
      _ -> {:error, :malformed}
    end
  end

  defp password(seed, _start, 0), do: {:ok, seed, 1..0//1}
  defp password(_seed, _start, length) when length > @max_length, do: {:error, :unsupported}

  # A single letter grows to two, then step 2 would need a third.
  defp password(<<_>>, start, length) when start + length - 1 > 2, do: {:error, :no_answer}

  defp password(seed, start, length) do
    digits = byte_size(Integer.to_string(start))

    with :ok <- Result.check(length * digits * digits <= @max_work, :unsupported),
         do: {:ok, seed, start..(start + length - 1)}
  end
end
