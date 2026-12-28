defmodule Aoc.Day04 do
  @moduledoc """
  Day 4: how few instructions, printed again and again, reproduce every legible colour of a barcode.

  With `count` instructions the same one prints the positions `i`, `i + count`, `i + 2 * count`, and so on,
  so these must not show two different colours. As many instructions as positions always suffice.
  """

  alias Aoc.{Day, Part, Result, Text}

  def day do
    %Day{
      number: 4,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1},
        %Part{naive: &part_two_naive/1, reference: &part_two/1, example: 2}
      ]
    }
  end

  @illegible ??

  @spec part_one_naive(String.t()) :: Aoc.result(non_neg_integer())
  def part_one_naive(input), do: solve_each(input, &fewest_instructions_naive/1)

  @spec part_two_naive(String.t()) :: Aoc.result(pos_integer())
  def part_two_naive(input), do: solve_joined(input, &fewest_instructions_naive/1)

  # Lays the barcode over itself, moved by every multiple of `count`: no two legible colours may differ.
  defp fewest_instructions_naive(barcode) do
    size = byte_size(barcode)

    Enum.find(1..size, fn count ->
      Enum.all?(count..size//count, fn shift ->
        agree?(barcode, binary_part(barcode, shift, size - shift))
      end)
    end)
  end

  defp agree?(<<a, _::binary>>, <<b, _::binary>>) when a != b and a != @illegible and b != @illegible, do: false
  defp agree?(<<_, barcode::binary>>, <<_, moved::binary>>), do: agree?(barcode, moved)
  defp agree?(_barcode, <<>>), do: true

  @spec part_one(String.t()) :: Aoc.result(non_neg_integer())
  def part_one(input), do: solve_each(input, &fewest_instructions/1)

  @spec part_two(String.t()) :: Aoc.result(pos_integer())
  def part_two(input), do: solve_joined(input, &fewest_instructions/1)

  defp fewest_instructions(barcode) do
    Enum.find(1..byte_size(barcode), fn count ->
      Enum.all?(0..(count - 1), &one_colour?(barcode, &1, count, @illegible))
    end)
  end

  # Follows one instruction through its positions. `colour` is the first legible one so far: comparing with the
  # previous position would accept `r?g`, as an illegible colour matches both its neighbours.
  defp one_colour?(barcode, position, _count, _colour) when position >= byte_size(barcode), do: true

  defp one_colour?(barcode, position, count, colour) do
    case :binary.at(barcode, position) do
      @illegible -> one_colour?(barcode, position + count, count, colour)
      seen when seen == colour or colour == @illegible -> one_colour?(barcode, position + count, count, seen)
      _different -> false
    end
  end

  defp solve_each(input, fewest) do
    with {:ok, barcodes} <- parse(input), do: {:ok, barcodes |> Enum.map(fewest) |> Enum.sum()}
  end

  defp solve_joined(input, fewest) do
    case parse(input) do
      {:ok, []} -> {:error, :no_answer}
      {:ok, barcodes} -> {:ok, barcodes |> Enum.join() |> fewest.()}
      error -> error
    end
  end

  defp parse(input), do: input |> Text.lines_of_words() |> Result.map(&barcode/1)

  defp barcode([word]), do: if(colours?(word), do: {:ok, word}, else: {:error, :malformed})
  defp barcode(_several_words), do: {:error, :malformed}

  defp colours?(<<colour, rest::binary>>) when colour in ~c"roygbv?", do: colours?(rest)
  defp colours?(rest), do: rest == <<>>
end
