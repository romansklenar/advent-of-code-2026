defmodule Aoc.CLI do
  @moduledoc "The command line: `main/1` is the entry of the escript."

  alias Aoc.{Bench, Day, Part, Solve}

  @usage """
  usage:
    solve [day ...]              answers on the real input, checked against the accepted ones
    solve --startup              nothing: the start-up alone, for cold measurements
    bench --check [day ...]      no timing: only checks that the versions agree
    bench --list [day ...]       every version, one per line: what the next command accepts
    bench <day> <part> <version> the warm time of one version (scripts/bench.sh runs each on its own)
  """

  def main(arguments) do
    case run(arguments) do
      true ->
        :ok

      false ->
        System.halt(1)

      :usage ->
        IO.write(@usage)
        System.halt(2)
    end
  end

  defp run(["solve", "--startup"]), do: true
  defp run(["solve" | days]), do: with_days(days, &Solve.run/1)
  defp run(["bench", "--check" | days]), do: with_days(days, &Bench.check/1)
  defp run(["bench", "--list" | days]), do: with_days(days, &Bench.list/1)

  defp run(["bench", day, part, version]) do
    with_days([day], fn [%Day{parts: parts} = day] ->
      names =
        for {part, index} <- Enum.with_index(parts, 1),
            {name, _} <- Part.versions(part),
            do: {"#{index}", "#{name}"}

      if {part, version} in names,
        do: Bench.run(day, String.to_integer(part), String.to_existing_atom(version)),
        else: :usage
    end)
  end

  defp run(_), do: :usage

  # The days with these numbers, or all of them; a day that does not exist is an error.
  defp with_days([], fun), do: Aoc.day_numbers() |> Enum.map(&Aoc.day/1) |> fun.()

  defp with_days(words, fun) do
    known = Map.new(Aoc.day_numbers(), &{"#{&1}", &1})

    if Enum.all?(words, &is_map_key(known, &1)),
      do: words |> Enum.map(&Aoc.day(known[&1])) |> fun.(),
      else: :usage
  end
end
