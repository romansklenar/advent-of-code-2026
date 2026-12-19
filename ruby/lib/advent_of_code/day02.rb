# frozen_string_literal: true

module AdventOfCode
  # Day 2: Fulminating Farmland. Waypoints repeat the colours r o y g b v forever; a robot
  # starts on red and each letter of the program sends it forward to the next waypoint of that
  # colour. Part one: how far does the program take it? Part two: rearrange the letters so that
  # every step goes as far as possible, and measure again. Notes and measurements: docs/day02.md.
  module Day02
    COLORS = "roygbv"
    NOT_A_COLOR = "^#{COLORS}".freeze
    WHITESPACE = " \t\r\n\f"
    LAP = COLORS.size
    # The colours after red, nearest to red first.
    AFTER_RED = COLORS.chars.drop(1).freeze

    module_function

    # The robot only moves forward, so the distance travelled is the index of the waypoint it
    # stops on: a full lap for every time it has to wrap around, plus the colour it ends on.
    # It wraps whenever the next colour is not further along the cycle than the current one.
    def part_one(input)
      at = 0 # red
      laps = 0
      color_indices(read_program(input)).each do |color|
        laps += 1 if color <= at
        at = color
      end
      (LAP * laps) + at
    end

    # The greedy order is every red first (a full lap each), then the other colours walking
    # backwards round the cycle, v b g y o: the same colour again is a full lap, and once it is
    # used up the nearest colour behind is the longest move left. Counted as in part one, every
    # letter starts a new lap except the first one after the reds (a step forward from red), and
    # the robot ends on the last colour it visits: the lowest non-red colour in the program.
    def part_two(input)
      program = read_program(input)
      last_color = AFTER_RED.find { |color| program.include?(color) }
      return LAP * program.size unless last_color # only reds: a lap each, ending on red

      (LAP * (program.size - 1)) + COLORS.index(last_color)
    end

    # The first straightforward version: add up the distance between neighbouring letters.
    def part_one_naive(input)
      "r#{read_program(input)}".each_char.each_cons(2).sum { |from, to| distance(from, to) }
    end

    # The first straightforward version: simulate the greedy rule over the letters still left.
    def part_two_naive(input)
      program = read_program(input)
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
    def read_program(input)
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
