defmodule Aoc.Bench do
  @moduledoc """
  The warm time of one call, comparable with the other ports, and the check that all versions agree.

  Each round and each sample runs in a new Erlang process: its heap starts small, so no sample pays for the
  garbage of the one before.
  """

  alias Aoc.{Data, Day, Part}

  # Nanoseconds.
  @sample 10_000_000
  @warm_up_round 500_000_000
  @warm_up_limit 20_000_000_000

  # So many rounds in a row must take the same time, give or take 3 %.
  @steady_rounds 5
  @steady 1.03

  @doc "Every version of every part gives the same outcome: an answer, but an example may also lack one."
  @spec check([Day.t()]) :: boolean()
  def check(days) do
    results =
      for day <- days, {part, index} <- Enum.with_index(day.parts, 1) do
        {agree?, text} = check(day, part)
        IO.puts("day #{day.number} part #{index}: #{text}")
        agree?
      end

    Enum.all?(results)
  end

  defp check(day, part) do
    outcomes = Part.outcomes(part, Day.bench_input(day, part))
    real? = Data.input(day.number) != nil

    case outcomes |> Keyword.values() |> Enum.uniq() do
      [{kind, _}] when kind == :ok or (kind == :error and not real?) ->
        refusal =
          if length(outcomes) < length(Part.versions(part)), do: " (naive refuses)", else: ""

        {true, Enum.join(Keyword.keys(outcomes), " == ") <> refusal}

      _ ->
        {false, "✗ they disagree or fail"}
    end
  end

  @spec list([Day.t()]) :: true
  def list(days) do
    for day <- days,
        {part, index} <- Enum.with_index(day.parts, 1),
        {name, _} <- Part.versions(part) do
      IO.puts("#{day.number} #{index} #{name}")
    end

    true
  end

  @doc """
  Prints the warm time of one version: the median of 21 samples of at least 10 ms (5 samples for calls over 100 ms).

  Before that the call repeats in rounds of half a second until five in a row agree within 3 %, for 20 s at most.
  The processor time tells how much other threads worked during the samples: 1.0× is one busy thread.
  """
  @spec run(Day.t(), pos_integer(), atom()) :: boolean()
  def run(day, index, name) do
    part = Enum.at(day.parts, index - 1)
    version = Part.versions(part)[name]
    input = Day.bench_input(day, part)
    call = fn -> Part.outcome(version, input) end

    {first_call, outcome} = in_new_process(fn -> time(call) end)

    {valid?, text} =
      case outcome do
        {:crash, problem} -> {false, "✗ #{problem}"}
        {:error, :unsupported} -> {true, "refuses this input"}
        _ -> {true, measure(call, first_call) <> jit_warning()}
      end

    IO.puts("day #{day.number} part #{index} #{name}: #{text}")
    valid?
  end

  defp measure(call, first_call) do
    {warm_up, {round, steady?}} = time(fn -> warm_up(call, [], now()) end)
    calls = max(1, trunc(@sample * 1.2 / round))
    count = if round > @sample * 10, do: 5, else: 21

    processor_start = processor_time()

    {elapsed, samples} =
      time(fn ->
        for _ <- 1..count,
            do: in_new_process(fn -> elem(time(fn -> repeat(call, calls) end), 0) / calls end)
      end)

    processor = (processor_time() - processor_start) / elapsed
    median = samples |> Enum.sort() |> Enum.at(div(count, 2))

    "#{format(median)}  (warm-up #{format(warm_up)}#{if not steady?, do: ", NOT STEADY"}, " <>
      "processor #{two_decimals(processor)}×, first call #{format(first_call)})"
  end

  # The mean time of a call in the last round, and whether the last rounds agree.
  defp warm_up(call, rounds, start) do
    rounds = Enum.take([in_new_process(fn -> round(call, now(), 0) end) | rounds], @steady_rounds)
    steady? = length(rounds) == @steady_rounds and Enum.max(rounds) <= Enum.min(rounds) * @steady

    if steady? or now() - start > @warm_up_limit,
      do: {hd(rounds), steady?},
      else: warm_up(call, rounds, start)
  end

  defp round(call, start, calls) do
    call.()
    elapsed = now() - start
    if elapsed < @warm_up_round, do: round(call, start, calls + 1), else: elapsed / (calls + 1)
  end

  defp repeat(_, 0), do: :ok

  defp repeat(call, times) do
    call.()
    repeat(call, times - 1)
  end

  defp in_new_process(fun), do: fun |> Task.async() |> Task.await(:infinity)

  # Without its just-in-time compiler Erlang interprets, and the numbers mean something else.
  defp jit_warning, do: if(:erlang.system_info(:emu_flavor) == :jit, do: "", else: " NO JIT")

  # Of all threads, in nanoseconds; Erlang gives milliseconds.
  defp processor_time, do: elem(:erlang.statistics(:runtime), 0) * 1_000_000

  defp now, do: System.monotonic_time(:nanosecond)

  @doc "How long `fun` took, in nanoseconds, and its result."
  def time(fun) do
    start = now()
    result = fun.()
    {now() - start, result}
  end

  @doc "A time in nanoseconds for people: `80.53 µs`."
  def format(time) when time < 1_000, do: "#{round(time)} ns"
  def format(time) when time < 1_000_000, do: "#{two_decimals(time / 1_000)} µs"
  def format(time), do: "#{two_decimals(time / 1_000_000)} ms"

  defp two_decimals(number), do: :erlang.float_to_binary(number / 1, decimals: 2)
end
