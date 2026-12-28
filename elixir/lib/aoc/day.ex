defmodule Aoc.Day do
  @moduledoc "A day: its number and its parts."

  alias Aoc.{Data, Part}

  @enforce_keys [:number, :parts]
  defstruct [:number, :parts]

  @type t :: %__MODULE__{number: pos_integer(), parts: [Part.t()]}

  @doc "The real input, else the part's example (CI has no real inputs)."
  def bench_input(%__MODULE__{number: number}, %Part{example: example}) do
    Data.input(number) || Data.example(number, example)
  end
end
