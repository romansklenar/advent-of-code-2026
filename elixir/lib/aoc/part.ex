defmodule Aoc.Part do
  @moduledoc """
  A puzzle part with up to three versions, on two days four, functions from the input text to `t:Aoc.result/1`.

  `reference` is what `solve` runs and the "same algorithm" benchmark measures; `naive` is the oracle
  for the others. `parallel` uses several cores and is never compared with other languages. `example` names the example (`NN.txt` is 0, `NN-P.txt` is P) that benchmarks use
  when the real input is missing.
  """

  @enforce_keys [:reference]
  defstruct [:naive, :reference, :best, :parallel, example: 0]

  @type version :: (String.t() -> Aoc.result(term()))
  @type t :: %__MODULE__{
          naive: version() | nil,
          reference: version(),
          best: version() | nil,
          parallel: version() | nil,
          example: non_neg_integer()
        }

  @typedoc "The answer as text, the kind of error, or a crash, which is always a bug."
  @type outcome :: Aoc.result(String.t()) | {:crash, String.t()}

  @doc "The versions that exist, by name."
  @spec versions(t()) :: keyword(version())
  def versions(%__MODULE__{} = part) do
    for name <- [:naive, :reference, :best, :parallel], version = Map.fetch!(part, name), do: {name, version}
  end

  @doc """
  Every version's outcome by its name. A naive version may refuse an input that would take it too long
  (`:unsupported`); it is then left out. No other version may abstain.
  """
  @spec outcomes(t(), String.t()) :: keyword(outcome())
  def outcomes(%__MODULE__{} = part, input) do
    for {name, version} <- versions(part),
        outcome = outcome(version, input),
        {name, outcome} != {:naive, {:error, :unsupported}},
        do: {name, outcome}
  end

  @doc "Runs one version. A crash is described without the values involved, which may be the real input."
  @spec outcome(version(), String.t()) :: outcome()
  def outcome(version, input) do
    case version.(input) do
      {:ok, answer} -> {:ok, to_string(answer)}
      {:error, kind} when kind in [:no_answer, :malformed, :unsupported] -> {:error, kind}
      _ -> {:crash, "returned neither an answer nor a known error"}
    end
  rescue
    # An integer of millions of digits: the one limit that exact integers have.
    SystemLimitError -> {:error, :unsupported}
    error -> {:crash, "#{inspect(error.__struct__)} at #{location(__STACKTRACE__)}"}
  catch
    kind, _ -> {:crash, "#{kind} at #{location(__STACKTRACE__)}"}
  end

  defp location(stacktrace) do
    Enum.find_value(stacktrace, "an unknown place", fn {_, _, _, info} ->
      if info[:line], do: "#{info[:file]}:#{info[:line]}"
    end)
  end
end
