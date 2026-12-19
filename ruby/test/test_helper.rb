# frozen_string_literal: true

require "minitest/autorun"
require_relative "../lib/advent_of_code"

module AdventOfCode
  # Base class for the per-day tests: `day 1` names the day, then `example`/`example(2)`
  # read its examples and `input` its real input (tests that need it skip without it).
  #
  # Every part is checked in every version: `assert_part 1, 42, input` runs `part_one`,
  # `part_one_naive` and `part_one_best` (those the day has) and expects 42 (or nil) from each.
  class DayTest < Minitest::Test
    class << self
      def day(number = nil)
        @day = number if number
        @day
      end
    end

    def solution = AdventOfCode.day(self.class.day)
    def example(part = nil) = AdventOfCode.example(self.class.day, part)

    def input
      AdventOfCode.input(self.class.day) or skip "#{AdventOfCode.input_path(self.class.day)} is missing"
    end

    # Every version of a part the day has: the reference one, its naive twin and the best variant.
    # `best: false` leaves the best variant out, for an input outside its narrower contract (day 6).
    def versions(part, best: true)
      AdventOfCode.versions(solution, PARTS.fetch(part)).reject { |name| !best && name.end_with?("_best") }
    end

    def assert_part(part, expected, *)
      versions(part).each { |method| assert_answer(expected, method, *) }
    end

    def assert_part_raises(part, input, error = ArgumentError, best: true)
      versions(part, best:).each do |method|
        assert_raises(error, "#{method}(#{input.inspect})") { solution.public_send(method, input) }
      end
    end

    # Every version of every part gives the same answer as the naive one (or the reference one,
    # when there is no naive version).
    def assert_versions_agree(*args)
      AdventOfCode.parts(solution).each_key do |part|
        oracle = versions(part).find { |name| name.end_with?("_naive") } || versions(part).first
        expected = solution.public_send(oracle, *args)
        (versions(part) - [oracle]).each { |method| assert_answer expected, method, *args }
      end
    end

    # `assert_equal` that also accepts an expected nil (minitest wants `assert_nil` for that).
    def assert_answer(expected, method, *args)
      actual = solution.public_send(method, *args)
      # A proc, so the message is only built when the assertion fails; long inputs cut, later args kept.
      message = -> { "#{method}(#{args.map { it.inspect[0, 200] }.join(', ')})" }
      expected.nil? ? assert_nil(actual, message) : assert_equal(expected, actual, message)
    end
  end
end
