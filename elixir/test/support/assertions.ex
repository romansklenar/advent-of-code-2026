defmodule Aoc.Assertions do
  @moduledoc """
  The assertions every day's tests share. Each takes a part, or a day for both its parts, and runs every version.

  Only the naive version may refuse an input as `:unsupported`, and only where the test says so with
  `naive_may_refuse: true`: otherwise nothing would be compared.
  """

  import ExUnit.Assertions

  alias Aoc.{Data, Day, Part}

  @doc "Every version gives this answer."
  def assert_answer(day_or_part, input, answer, options \\ []) do
    assert_outcome(day_or_part, input, {:ok, to_string(answer)}, options)
  end

  @doc "Every version fails with this kind of error."
  def assert_error(day_or_part, input, kind, options \\ [])
      when kind in [:no_answer, :malformed, :unsupported] do
    assert_outcome(day_or_part, input, {:error, kind}, options)
  end

  @doc "Every version gives the same answer or the same kind of error."
  def assert_agreement(%Day{parts: parts}, input),
    do: Enum.each(parts, &assert_agreement(&1, input))

  def assert_agreement(%Part{} = part, input) do
    [{_, first} | _] = Part.versions(part)
    assert_outcome(part, input, Part.outcome(first, input), [])
  end

  @doc """
  Every version gives the accepted answers on the real input, or it is a naive one that refuses it. Checks nothing
  where the input (CI) or the answers (the benchmark VM) are missing. Failures show neither of them.
  """
  def assert_accepted_answers(%Day{number: number, parts: parts}) do
    input = Data.input(number)

    for {part, index} <- Enum.with_index(parts, 1),
        accepted = input && Data.accepted_answer(number, index),
        {name, outcome} <- Part.outcomes(part, input) do
      if outcome != {:ok, accepted}, do: flunk("part #{index} #{name}: not the accepted answer")
    end
  end

  defp assert_outcome(%Day{parts: parts}, input, wanted, options) do
    Enum.each(parts, &assert_outcome(&1, input, wanted, options))
  end

  defp assert_outcome(%Part{} = part, input, wanted, options) do
    for {name, version} <- Part.versions(part) do
      outcome = Part.outcome(version, input)

      allowed? = Keyword.get(options, :naive_may_refuse, false)
      refusal? = allowed? and name == :naive and outcome == {:error, :unsupported}
      label = "#{name} on #{inspect(binary_part(input, 0, min(60, byte_size(input))))}"

      if match?({:crash, _}, outcome), do: flunk("#{label}: #{inspect(outcome)}")

      if not refusal?,
        do: assert(outcome == wanted, "#{label}: #{inspect(outcome)}, wanted #{inspect(wanted)}")
    end
  end
end
