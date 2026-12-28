defmodule Aoc.Day05 do
  @moduledoc """
  Day 5: the numbers that the buttons of a microwave can put on its display, starting from 0.

  Part one has no limit on the digits and part two has, so one search cannot serve both.
  """

  alias Aoc.{Day, Part, Result, Text}
  alias Aoc.Day05.Best

  def day do
    %Day{
      number: 5,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1},
        %Part{naive: &part_two_naive/1, reference: &part_two/1, best: &Best.part_two/1}
      ]
    }
  end

  # A display is the most digits it shows and the largest number of that length.
  @four_digits {4, 9_999}

  # Part one has no display limit, but the numbers are exact and a replacement can multiply their length with
  # every press. These two limits keep the search from filling the memory.
  @thousand_digits {1_000, Integer.pow(10, 1_000) - 1}
  @most_values 1_000_000

  # In three presses an input of n bytes makes about n³ digits at most, so this bounds the naive version.
  @most_naive_bytes 300

  @spec part_one_naive(String.t()) :: Aoc.result(non_neg_integer())
  def part_one_naive(input) do
    with {:ok, labels} <- naive_labels(input) do
      shown = Enum.reduce(1..3, MapSet.new(["0"]), fn _press, shown -> press_labels(shown, labels, :infinity) end)

      # The same limit as in the reference.
      if Enum.any?(shown, &(byte_size(&1) > 1_000)), do: {:error, :unsupported}, else: sum_texts(shown)
    end
  end

  @spec part_two_naive(String.t()) :: Aoc.result(non_neg_integer())
  def part_two_naive(input) do
    with {:ok, labels} <- naive_labels(input), do: sum_texts(press_until_settled(MapSet.new(["0"]), labels))
  end

  defp press_until_settled(shown, labels) do
    case press_labels(shown, labels, 4) do
      ^shown -> shown
      more -> press_until_settled(more, labels)
    end
  end

  # Presses every button on every value, also on those pressed before. An atom is greater than any number.
  defp press_labels(shown, labels, most_digits) do
    for text <- shown,
        label <- labels,
        new = press_label(label, text),
        byte_size(new) <= most_digits,
        into: shown,
        do: new
  end

  defp press_label("oct", text), do: text |> String.to_integer() |> Integer.to_string(8)
  defp press_label("bksp", text), do: text |> binary_part(0, byte_size(text) - 1) |> without_leading_zeros()
  defp press_label("*" <> n, text), do: Integer.to_string(String.to_integer(text) * String.to_integer(n))
  defp press_label("/" <> n, text), do: Integer.to_string(div(String.to_integer(text), String.to_integer(n)))

  defp press_label(label, text) do
    case :binary.split(label, "->") do
      [digits] -> without_leading_zeros(text <> digits)
      [from, to] -> text |> String.replace(from, to) |> without_leading_zeros()
    end
  end

  defp without_leading_zeros(text) do
    case String.trim_leading(text, "0") do
      "" -> "0"
      digits -> digits
    end
  end

  defp sum_texts(texts), do: {:ok, texts |> Enum.map(&String.to_integer/1) |> Enum.sum()}

  # Reads the buttons too, only to reject what the reference rejects.
  defp naive_labels(input) do
    with {:ok, _} <- parse(input) do
      if byte_size(input) > @most_naive_bytes,
        do: {:error, :unsupported},
        else: Result.map(Text.words(input), &label/1)
    end
  end

  @spec part_one(String.t(), pos_integer()) :: Aoc.result(non_neg_integer())
  def part_one(input, most_values \\ @most_values) do
    with {:ok, buttons} <- parse(input),
         {:ok, seen} <- press_times(3, [0], MapSet.new([0]), buttons, most_values),
         do: {:ok, Enum.sum(seen)}
  end

  # Presses every button on the values that the press before reached for the first time.
  defp press_times(0, _newest, seen, _buttons, _most_values), do: {:ok, seen}

  defp press_times(presses, newest, seen, buttons, most_values) do
    pressed =
      Result.reduce(newest, {[], seen}, fn shown, found ->
        Result.reduce(buttons, found, fn button, found ->
          with value when value != nil <- press(button, shown, @thousand_digits),
               {_, seen} = found = add(value, found),
               true <- MapSet.size(seen) <= most_values do
            {:ok, found}
          else
            _ -> {:error, :unsupported}
          end
        end)
      end)

    with {:ok, {newest, seen}} <- pressed, do: press_times(presses - 1, newest, seen, buttons, most_values)
  end

  @spec part_two(String.t()) :: Aoc.result(non_neg_integer())
  def part_two(input) do
    with {:ok, buttons} <- parse(input), do: {:ok, Enum.sum(reachable([0], MapSet.new([0]), buttons))}
  end

  # Breadth-first search, one level per call.
  defp reachable([], seen, _buttons), do: seen

  defp reachable(newest, seen, buttons) do
    {newest, seen} =
      for shown <- newest, button <- buttons, new = press(button, shown, @four_digits), reduce: {[], seen} do
        found -> add(new, found)
      end

    reachable(newest, seen, buttons)
  end

  defp add(value, {newest, seen} = found) do
    if MapSet.member?(seen, value), do: found, else: {[value | newest], MapSet.put(seen, value)}
  end

  @doc false
  # The value after a press, or nil if the display is too short for it.
  def press({:append, number, shift}, shown, display), do: fit(shown * shift + number, display)
  def press({:multiply, number}, shown, display), do: fit(shown * number, display)
  def press({:divide, number}, shown, _display), do: div(shown, number)
  def press(:backspace, shown, _display), do: div(shown, 10)
  def press(:octal, shown, display), do: shown |> Integer.to_string(8) |> read(display)

  def press({:replace, from, to}, shown, display),
    do: shown |> Integer.to_string() |> :binary.replace(from, to, [:global]) |> read(display)

  defp fit(value, {_, largest}) when value <= largest, do: value
  defp fit(_value, _display), do: nil

  # Compares the length first, as reading a very long number is slow.
  defp read(text, {most_digits, _}) when byte_size(text) <= most_digits, do: String.to_integer(text)
  defp read("0" <> rest, display), do: read(rest, display)
  defp read(_text, _display), do: nil

  @doc false
  def parse(input) do
    Result.map(Text.words(input), fn word ->
      with {:ok, label} <- label(word), do: button(label)
    end)
  end

  defp label("[" <> rest) do
    case :binary.split(rest, "]") do
      [label, ""] -> {:ok, label}
      _ -> {:error, :malformed}
    end
  end

  defp label(_word), do: {:error, :malformed}

  defp button("oct"), do: {:ok, :octal}
  defp button("bksp"), do: {:ok, :backspace}
  defp button("*" <> digits), do: with({:ok, number} <- number(digits), do: {:ok, {:multiply, number}})

  defp button("/" <> digits) do
    case number(digits) do
      {:ok, 0} -> {:error, :malformed}
      {:ok, number} -> {:ok, {:divide, number}}
      error -> error
    end
  end

  defp button(label) do
    case :binary.split(label, "->") do
      [digits] ->
        # The leading zeros of the label count, unless the display shows 0.
        with {:ok, number} <- number(digits),
             do: {:ok, {:append, number, Integer.pow(10, byte_size(digits))}}

      [from, to] ->
        with {:ok, _} <- number(from), {:ok, _} <- number(to), do: {:ok, {:replace, from, to}}
    end
  end

  # Only digits: `Text.to_number/1` would also accept a sign.
  defp number(<<first, _::binary>> = digits) when first in ?0..?9, do: Text.to_number(digits)
  defp number(_text), do: {:error, :malformed}
end
