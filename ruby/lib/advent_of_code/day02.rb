# frozen_string_literal: true

module AdventOfCode
  # Day 2: Fulminating Farmland. Waypoints repeat the colours r o y g b v forever; a robot
  # starts on red and each letter of the program sends it forward to the next waypoint of that
  # colour. Part one: how far does the program take it? Part two: rearrange the letters so that
  # every step goes as far as possible, and measure again. Notes and measurements: docs/day02.md.
  module Day02
    COLORS = "roygbv"
    NOT_A_COLOR = "^#{COLORS}".freeze
    WHITESPACE = " \t\r\n"
    LAP = COLORS.size
    # Where the greedy robot of part two can end up after red, nearest to red first.
    AFTER_RED = COLORS.chars.drop(1).freeze
    # Byte => colour index (r = 0 ... v = 5) for part_one_fast; nil for any other byte.
    COLOR_BY_BYTE = Array.new(256).tap do |table|
      COLORS.each_byte.with_index { |byte, color| table[byte] = color }
    end.freeze

    module_function

    # The robot only moves forward, so the distance travelled is the index of the waypoint it
    # stops on: a full lap for every time it has to wrap around, plus the colour it ends on.
    # It wraps whenever the next colour is not further along the cycle than the current one.
    def part_one(input)
      program = program(input)
      at = 0 # red
      laps = 0
      color_indices(program).each do |color|
        laps += 1 if color <= at
        at = color
      end
      (LAP * laps) + at
    end

    # The greedy robot first uses up every red (a full lap each). Then the furthest move is
    # always to the nearest colour *behind* it that is still left, where it again uses up every
    # letter of that colour. So it visits each colour once, walking backwards: r, v, b, g, y, o.
    # Every letter costs a full lap except the hops between colours, and those hops together
    # fall short by the way from red back to the last colour visited: the lowest one present.
    def part_two(input)
      program = program(input)
      last_stop = AFTER_RED.find { |color| program.include?(color) }
      return LAP * program.size unless last_stop

      (LAP * (program.size - 1)) + COLORS.index(last_stop)
    end

    # Speed-first twin of part_one (about 1.8x faster on the real input, see docs/day02.md): the
    # same lap counting, but reading the bytes in place through a lookup table instead of
    # building an Array of colour indices first.
    def part_one_fast(input)
      program = program(input)
      at = 0 # red
      laps = 0
      index = 0
      while index < program.bytesize
        color = COLOR_BY_BYTE[program.getbyte(index)]
        laps += 1 if color <= at
        at = color
        index += 1
      end
      (LAP * laps) + at
    end

    # The first straightforward version: add up the distance between neighbouring letters.
    def part_one_naive(input)
      program = program(input)
      "r#{program}".each_char.each_cons(2).sum { |from, to| distance(from, to) }
    end

    # The first straightforward version: simulate the greedy rule over the letters still left.
    def part_two_naive(input)
      program = program(input)
      left = program.chars.tally
      at = "r"
      program.size.times.sum do
        target = left.keys.max_by { |color| distance(at, color) }
        left[target] -= 1
        left.delete(target) if left[target].zero?
        distance(at, target).tap { at = target }
      end
    end

    # The program without whitespace; a letter that is not a colour is malformed input.
    def program(input)
      letters = input.delete(WHITESPACE)
      raise ArgumentError, "not a program: #{letters[0, 40].inspect}" unless letters.count(NOT_A_COLOR).zero?

      letters
    end

    # The program as colour indices (r = 0 ... v = 5): `tr` maps the letters to the bytes 0..5
    # in C, which is several times faster than looking each letter up in Ruby.
    def color_indices(program) = program.tr(COLORS, "\0-\5").bytes

    # How far the robot moves from a waypoint of one colour to the next one of another:
    # one to five steps forward, or a full lap for the same colour.
    def distance(from, to) = ((COLORS.index(to) - COLORS.index(from) - 1) % LAP) + 1
  end
end
