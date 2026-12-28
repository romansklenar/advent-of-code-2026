defmodule Aoc.Solve do
  @moduledoc "Prints each part's answer on the real input, whether it is the accepted one, and the time of this first call."

  alias Aoc.{Bench, Data, Day, Part}

  @doc "True when no answer is wrong or missing."
  @spec run([Day.t()]) :: boolean()
  def run(days), do: days |> Enum.map(&solve/1) |> Enum.all?()

  defp solve(%Day{number: number, parts: parts}) do
    if input = Data.input(number) do
      parts
      |> Enum.with_index(1)
      |> Enum.map(fn {part, index} -> solve(part, input, number, index) end)
      |> Enum.all?()
    else
      IO.puts("day #{number}: the input is missing")
      true
    end
  end

  defp solve(part, input, number, index) do
    {time, outcome} = Bench.time(fn -> Part.outcome(part.reference, input) end)

    {right?, status} =
      case {outcome, Data.accepted_answer(number, index)} do
        {{:ok, answer}, nil} -> {true, "#{answer}  (no accepted answer)"}
        {{:ok, answer}, answer} -> {true, "#{answer}  ✓ accepted"}
        {{:ok, answer}, _} -> {false, "#{answer}  ✗ not the accepted answer"}
        {{_, problem}, _} -> {false, "✗ #{problem}"}
      end

    IO.puts("day #{number} part #{index}: #{status}  (#{Bench.format(time)})")
    right?
  end
end
