# frozen_string_literal: true

module AdventOfCode
  # Well-formed input that a solution does not handle: a number beyond the signed 64-bit range
  # the other ports compute in, or a layout outside the documented model (day 10: two robots in
  # one room, day 12: a doorway off the middle of a side). A subclass of ArgumentError, so code
  # that only tells good input from bad still sees an error.
  class Unsupported < ArgumentError; end

  # Ruby's Integers never overflow; the other ports use checked 64-bit integers. These explicit
  # bounds make Ruby refuse the same inputs (docs/algorithms.md, "Decisions that cut across days").
  module Int64
    MAX = 9_223_372_036_854_775_807
    MIN = -MAX - 1

    module_function

    # `value`, or Unsupported when it does not fit in a signed 64-bit integer.
    def check(value)
      raise Unsupported, "#{value} does not fit in 64 bits" if value > MAX || value < MIN

      value
    end

    # `number` (an Integer, Rational or Complex of them), or Unsupported when a numerator or
    # denominator does not fit in 64 bits: the other ports' fractions are checked 64-bit pairs.
    # Ruby checks the reduced fraction, so a port that multiplies before it reduces may refuse a
    # little earlier.
    def check_fraction(number)
      number.rect.each do |part|
        check(part.numerator)
        check(part.denominator)
      end
      number
    end
  end
end
