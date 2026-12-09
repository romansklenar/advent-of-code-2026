# frozen_string_literal: true

require_relative "test_helper"

# Regression test: every solved part must still give the answer adventofcode.com accepted.
# Answers (`data/answers.txt`) and inputs are derived from the private puzzle input and
# gitignored, so a day is skipped when either is missing.
class AnswersTest < Minitest::Test
  ANSWERS = AdventOfCode.answers

  AdventOfCode.days.each do |number, solution|
    AdventOfCode.parts(solution).each do |part, method|
      define_method("test_day#{AdventOfCode.padded(number)}_part#{part}") do
        expected = ANSWERS[[number, part]] or skip "no accepted answer"
        input = AdventOfCode.input(number) or skip "no input"

        assert_equal expected, solution.public_send(method, input).to_s
      end
    end
  end
end
