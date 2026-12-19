# frozen_string_literal: true

module AdventOfCode
  # Well-formed input outside the documented model of a solution (day 10: two robots in one
  # room, day 12: a doorway off the middle of a side). A subclass of ArgumentError, so code that
  # only tells good input from bad still sees an error.
  class Unsupported < ArgumentError; end
end
