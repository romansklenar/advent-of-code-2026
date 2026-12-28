defmodule Aoc.Data do
  @moduledoc "The puzzle data every language shares."

  @doc "The real input, or nil when it is missing or blank (inputs are gitignored)."
  def input(day) do
    text = read("inputs/#{two_digits(day)}.txt")
    if text && Aoc.Text.words(text) != [], do: text
  end

  @doc "`examples/NN.txt`, or `NN-P.txt` for an extra example. They are committed, so a missing one is a bug."
  def example(day, extra \\ 0) do
    name = two_digits(day) <> if(extra > 0, do: "-#{extra}", else: "")
    read("examples/#{name}.txt") || raise "no example #{name}.txt"
  end

  @doc "The accepted answer from `answers.txt` (`NN P answer`), or nil when there is none."
  def accepted_answer(day, part) do
    prefix = "#{two_digits(day)} #{part} "

    (read("answers.txt") || "")
    |> String.split("\n")
    |> Enum.find_value(fn line ->
      if String.starts_with?(line, prefix), do: String.replace_prefix(line, prefix, "")
    end)
  end

  defp read(path) do
    case File.read(Path.join(directory(), path)) do
      {:ok, text} -> text
      {:error, :enoent} -> nil
    end
  end

  # AOC_DATA, else ../data, as every command runs from elixir/. Raises when there are no examples, so
  # that a wrong path cannot silently skip the checks of the accepted answers.
  defp directory do
    directory = System.get_env("AOC_DATA", "../data")

    if File.exists?(Path.join(directory, "examples/01.txt")),
      do: directory,
      else: raise("no puzzle data in #{directory}; set AOC_DATA")
  end

  defp two_digits(day), do: String.pad_leading("#{day}", 2, "0")
end
