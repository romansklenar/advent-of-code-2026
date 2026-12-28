defmodule Aoc.Day05.Best do
  @moduledoc """
  Day 5, part two: the search of the reference with an array of flags and without text.

  Only a replacement of more than one digit still goes through the reference's text.
  """

  alias Aoc.Day05

  @four_digits {4, 9_999}

  @spec part_two(String.t()) :: Aoc.result(non_neg_integer())
  def part_two(input) do
    with {:ok, buttons} <- Day05.parse(input) do
      # The flag of a value is at value + 1, as :atomics counts from 1.
      seen = :atomics.new(10_000, [])
      :atomics.put(seen, 1, 1)
      {:ok, search([0], [], seen, Enum.map(buttons, &prepare/1), 0)}
    end
  end

  # A longer text cannot fit the display, unless it is mostly zeros.
  defp prepare({:replace, <<digit>>, to}) when byte_size(to) <= 4,
    do: {:replace_digit, digit - ?0, String.to_integer(to), Integer.pow(10, byte_size(to))}

  defp prepare(button), do: button

  # Breadth first: `next` collects the level after the one that is being pressed.
  defp search([], [], _seen, _buttons, sum), do: sum
  defp search([], next, seen, buttons, sum), do: search(next, [], seen, buttons, sum)

  defp search([shown | rest], next, seen, buttons, sum),
    do: search(rest, press_all(buttons, shown, next, seen), seen, buttons, sum + shown)

  # A value too long for the display is nil, which ends the attempt in a `for`.
  defp press_all(buttons, shown, next, seen) do
    for button <- buttons,
        value = press(button, shown),
        value <= 9_999 and :atomics.exchange(seen, value + 1, 1) == 0,
        reduce: next do
      next -> [value | next]
    end
  end

  defp press({:replace_digit, from, to, shift}, shown), do: replace_digit(shown, from, to, shift)
  defp press(:octal, shown), do: octal(shown)
  defp press(button, shown), do: Day05.press(button, shown, @four_digits)

  defp replace_digit(from, from, to, _shift), do: to
  defp replace_digit(shown, _from, _to, _shift) when shown < 10, do: shown

  defp replace_digit(shown, from, to, shift) do
    left = replace_digit(div(shown, 10), from, to, shift)
    if rem(shown, 10) == from, do: left * shift + to, else: left * 10 + rem(shown, 10)
  end

  defp octal(shown) when shown < 8, do: shown
  defp octal(shown), do: octal(div(shown, 8)) * 10 + rem(shown, 8)
end
