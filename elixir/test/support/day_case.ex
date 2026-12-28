defmodule Aoc.DayCase do
  @moduledoc """
  What the tests of every day share: `use Aoc.DayCase, day: Aoc.Day01`.

  A test finds the day, `part_one` and `part_two` in its context. Its random numbers are the same in every run.
  """

  use ExUnit.CaseTemplate

  using options do
    quote do
      import Aoc.Assertions

      setup_all do
        day = unquote(options[:day]).day()
        %{day: day, part_one: hd(day.parts), part_two: Enum.at(day.parts, 1)}
      end

      test "accepted answers", %{day: day} do
        assert_accepted_answers(day)
      end
    end
  end

  setup do
    :rand.seed(:exsss, 1)
    :ok
  end
end
