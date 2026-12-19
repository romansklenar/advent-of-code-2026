# frozen_string_literal: true

require_relative "test_helper"

# Regression test: every solved part must still give the answer adventofcode.com accepted, in
# the reference version and the best variant.
# Answers (`data/answers.txt`) and inputs are derived from the private puzzle input and
# gitignored, so a day is skipped when either is missing.
class AnswersTest < Minitest::Test
  ANSWERS = AdventOfCode.answers

  # The reference (`test_day01_part1`) and, where the day has one, the best variant
  # (`test_day03_part1_best`); the naive versions are too slow for some real inputs.
  AdventOfCode.days.each do |number, solution|
    AdventOfCode.parts(solution).each do |part, method|
      AdventOfCode.versions(solution, method).reject { |name| name.end_with?("_naive") }.each do |name|
        suffix = name.to_s.delete_prefix(method.to_s)
        define_method("test_day#{AdventOfCode.padded(number)}_part#{part}#{suffix}") do
          expected = ANSWERS[[number, part]] or skip "no accepted answer"
          input = AdventOfCode.input(number) or skip "no input"

          assert_equal expected, solution.public_send(name, input).to_s
        end
      end
    end
  end
end
