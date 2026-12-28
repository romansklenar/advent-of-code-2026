defmodule Aoc.Text do
  @moduledoc """
  Reading the input as bytes.

  `String.split/1` and `String.trim/1` know the blanks of Unicode, but not all control characters. Here every
  byte up to the space separates words, so also the `\\r` of a `\\r\\n`, and nothing else does.
  """

  @blanks for byte <- 0..?\s, do: <<byte>>

  @doc "The words of the whole text."
  @spec words(String.t()) :: [String.t()]
  def words(text), do: words(text, @blanks)

  defp words(text, blanks), do: :binary.split(text, blanks, [:global, :trim_all])

  @doc "The words of every line that is not blank. Only `\\n` ends a line."
  @spec lines_of_words(String.t()) :: [[String.t()]]
  def lines_of_words(text) do
    # Compiled once: preparing the 33 patterns again for every line would cost more than the splitting.
    blanks = :binary.compile_pattern(@blanks)

    for line <- :binary.split(text, "\n", [:global]), words = words(line, blanks), words != [], do: words
  end

  @doc "Whether `allowed?` holds for every byte of a word."
  @spec all_bytes?(String.t(), (byte() -> boolean())) :: boolean()
  def all_bytes?(<<byte, rest::binary>>, allowed?), do: allowed?.(byte) and all_bytes?(rest, allowed?)
  def all_bytes?(<<>>, _allowed?), do: true

  @doc """
  The integer a whole word stands for, with an optional sign (`+7` too), of any size.

  It rescues, as `Integer.parse/1`, which returns the rest of `5x`, is 3.6 times slower.
  """
  @spec to_number(String.t()) :: Aoc.result(integer())
  def to_number(word) do
    {:ok, String.to_integer(word)}
  rescue
    ArgumentError -> {:error, :malformed}
  end
end
