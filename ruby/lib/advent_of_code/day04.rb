# frozen_string_literal: true

module AdventOfCode
  # Day 4: Perilous Pier. Each line is a barcode of colors (`roygbv`) with unreadable spots (`?`).
  # A printer repeats a list of instructions until the barcode is long enough, so the cheapest
  # list is the barcode's shortest period: the smallest p for which every residue class
  # (positions i, i + p, i + 2p, ...) holds at most one known color. Part one sums the periods of
  # all lines, part two treats the whole document, line breaks removed, as one barcode.
  # Notes and measurements: docs/day04.md.
  module Day04
    UNKNOWN = "?".ord
    WHITESPACE = " \t\r\n\f\v"
    NOT_IN_A_BARCODE = "^roygbv?#{WHITESPACE}".freeze

    module_function

    # Every line on its own, repeated barcodes too: the shared reference algorithm solves each
    # line (docs/day04.md). An empty document sums to 0.
    def part_one(input) = checked(input).split.sum { |barcode| min_period(barcode) }

    # nil for an empty document: there is no barcode to print.
    def part_two(input) = min_period(checked(input).delete(WHITESPACE))

    # The first straightforward version: every period is checked position by position from the
    # left, remembering the color seen in each residue class.
    def part_one_naive(input) = checked(input).split.sum { |barcode| min_period_naive(barcode) }
    def part_two_naive(input) = min_period_naive(checked(input).split.join)

    # One barcode per line; blank lines, surrounding spaces and CRLF are skipped. Any character
    # but the six colors, `?` and whitespace is malformed input (one `count` over the whole text).
    def checked(input)
      raise ArgumentError, "a barcode holds only roygbv and ?" unless input.count(NOT_IN_A_BARCODE).zero?

      input
    end

    def min_period(barcode)
      (1..barcode.size).find { |period| fits?(barcode, period) }
    end

    # Class by class rather than left to right: a period that does not fit almost always fails
    # within the first class after a few dozen positions (see docs/day04.md).
    # `Integer#times` is written in Ruby, so YJIT compiles it together with the block: twice as
    # fast here as `(0...period).all?`, which calls the block from C.
    def fits?(barcode, period)
      period.times { |offset| return false unless one_color?(barcode, offset, period) }
      true
    end

    # At most one known color at offset, offset + period, offset + 2 * period, ...
    # A `while` loop for the same reason: twice as fast as `offset.step(..., period) { }`.
    def one_color?(barcode, offset, period)
      color = nil
      index = offset
      while index < barcode.bytesize
        byte = barcode.getbyte(index)
        unless byte == UNKNOWN
          color ||= byte
          return false if byte != color
        end
        index += period
      end
      true
    end

    # The best variant, the port's fastest (the `_fast` twins from before the shared reference;
    # docs/day04.md): part one solves each distinct barcode once (`tally`), and both loops over
    # periods and offsets are `while` loops, so no block is called and none is left with `return`.
    def part_one_best(input)
      checked(input).split.tally.sum { |barcode, count| min_period_best(barcode) * count }
    end

    def part_two_best(input) = min_period_best(checked(input).delete(WHITESPACE))

    def min_period_best(barcode)
      period = 1
      while period <= barcode.size
        return period if fits_best?(barcode, period)

        period += 1
      end
      nil
    end

    def fits_best?(barcode, period)
      offset = 0
      while offset < period
        return false unless one_color?(barcode, offset, period)

        offset += 1
      end
      true
    end

    def min_period_naive(barcode)
      (1..barcode.size).find { |period| fits_naive?(barcode, period) }
    end

    def fits_naive?(barcode, period)
      pattern = Array.new(period)
      barcode.each_char.with_index.all? do |color, index|
        next true if color == "?"

        (pattern[index % period] ||= color) == color
      end
    end
  end
end
