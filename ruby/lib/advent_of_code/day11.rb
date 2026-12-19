# frozen_string_literal: true

require_relative "limits"

module AdventOfCode
  # Day 11: Sprawling Warehouse. A one-register program: every line either adds a constant to
  # the accumulator or replaces it with a constant minus the accumulator, optionally only when
  # the accumulator is below or above a threshold. Part one runs it on 2026; part two counts
  # every integer (negative ones too) that the program turns into 2026. Notes and
  # measurements: docs/day11.md.
  #
  # Part two runs the program forwards on a count: how many of the inputs that could reach 2026
  # end up on each value, kept as the places where that count changes (see `part_two`).
  module Day11
    ITEM = 2026

    # `acc = acc + constant` or, when `mirror`, `acc = constant - acc`. A condition splits the
    # integers at `cut` into a lower half-line (..cut) and an upper one (cut + 1..): the
    # instruction runs only on the lower one (`acc < Y`, cut Y - 1) or only on the upper one
    # (`acc > Y`, cut Y). Without a condition `side` is nil and it always runs.
    class Instruction
      LINE = /\Aacc = (?:acc \+ (-?\d+)|(-?\d+) - acc)(?: if acc ([<>]) (-?\d+))?\z/

      attr_reader :mirror, :constant, :side, :cut

      def self.parse(line)
        match = LINE.match(line) or raise ArgumentError, "unknown instruction: #{line.inspect}"
        added, mirrored, comparison, threshold = match.captures
        mirror = added.nil?
        constant = Int64.check(Integer(added || mirrored, 10))
        return new(mirror, constant) unless comparison

        limit = Int64.check(Integer(threshold, 10))
        comparison == "<" ? new(mirror, constant, :lower, limit - 1) : new(mirror, constant, :upper, limit)
      end

      def initialize(mirror, constant, side = nil, cut = nil)
        @mirror = mirror
        @constant = constant
        @side = side
        @cut = cut
      end

      def run(acc) = runs?(acc) ? Int64.check(apply(acc)) : acc
      def apply(acc) = mirror ? constant - acc : acc + constant
      def undo(acc) = mirror ? constant - acc : acc - constant

      def runs?(acc)
        case side
        when :lower then acc <= cut
        when :upper then acc > cut
        else true
        end
      end

      # The values the instruction turns into `range` when it runs (a mirror swaps the ends).
      def undo_range(range) = mirror ? undo(range.end)..undo(range.begin) : undo(range.begin)..undo(range.end)

      # Moves a change of count (see `part_two`) where the instruction takes it: a shift moves
      # it by the constant; a mirror turns the step up between at - 1 and at into a step down
      # between constant - at and constant - at + 1.
      def move(change)
        if mirror
          change.at = Int64.check(constant - change.at + 1)
          change.inputs = -change.inputs
        else
          change.at = Int64.check(change.at + constant)
        end
      end

      # For the naive version: the values the instruction turns into `range`, as at most two
      # ranges: where it runs, the undone range; where it does not, the range itself.
      def preimage_pieces(range)
        case side
        when :lower then [clip(undo_range(range), nil, cut), clip(range, cut + 1, nil)]
        when :upper then [clip(undo_range(range), cut + 1, nil), clip(range, nil, cut)]
        else [undo_range(range)]
        end.compact
      end

      private

      # `range` limited to low..high (nil: no limit on that side), or nil when nothing is left.
      def clip(range, low, high)
        first = low ? [range.begin, low].max : range.begin
        last = high ? [range.end, high].min : range.end
        first..last if first <= last
      end
    end

    # From value `at` upwards, `inputs` more inputs reach each value (fewer, when negative): the
    # number of inputs that reach a value v is the sum of `inputs` over every change at or below v.
    Change = Struct.new(:at, :inputs)

    module_function

    def part_one(input) = program(input).reduce(ITEM) { |acc, instruction| instruction.run(acc) }

    # Every instruction moves |acc| by at most |constant|, so only inputs within `bound` of 0 can
    # end on 2026. Start with each of them counted once (one step up at -bound, one down after
    # +bound) and run the program forwards on the changes of count: each moves where the
    # instruction takes its value. A condition cuts the count at its boundary: the inputs that
    # sit just below it stay behind on one side and move on the other, so one pair of changes,
    # one moved and one not, makes up for it. The list grows by at most two per condition and
    # is never sorted or merged; its length does not depend on how fragmented the set of inputs
    # becomes (the shared reference, from the Go port; docs/algorithms.md).
    def part_two(input)
      program = program(input)
      bound = program.sum(ITEM.abs) { |instruction| instruction.constant.abs }
      changes = [Change.new(-bound, 1), Change.new(Int64.check(bound + 1), -1)]
      program.each { |instruction| changes.concat(run_on_changes(instruction, changes)) }
      Int64.check(inputs_up_to(changes, ITEM))
    end

    # Moves every change the instruction runs on, and returns the pair that a condition's cut
    # needs. `boundary` is the lowest value above the cut: `below` counts the inputs that reach
    # the value just below it.
    def run_on_changes(instruction, changes)
      boundary = instruction.side && (instruction.cut + 1)
      below = boundary ? inputs_up_to(changes, boundary - 1) : 0
      changes.each { |change| instruction.move(change) if instruction.runs?(change.at) }
      return [] if below.zero?

      lower = Change.new(boundary, -below)
      upper = Change.new(boundary, below)
      instruction.move(instruction.side == :lower ? lower : upper)
      [lower, upper]
    end

    # How many inputs reach `value`.
    def inputs_up_to(changes, value) = changes.sum { |change| change.at <= value ? change.inputs : 0 }

    # The first straightforward version of part two, an independent cross-check: run the program
    # backwards on sets of integers, sorted lists of disjoint ranges starting from 2026 alone.
    # Undo every range of every step on its own (at most two pieces each: an instruction is a
    # shift or a mirror on its half-line), then sort the pieces and merge the ones that touch.
    def part_two_naive(input)
      program(input).reverse_each.reduce([ITEM..ITEM]) do |ranges, instruction|
        normalise(ranges.flat_map { instruction.preimage_pieces(it) })
      end.sum(&:size)
    end

    # One instruction per line; blank lines, surrounding spaces and CRLF are ignored.
    def program(input) = input.lines.map(&:strip).reject(&:empty?).map { Instruction.parse(it) }

    # Sorted, with overlapping or adjacent ranges merged.
    def normalise(ranges)
      ranges.sort_by(&:begin).each_with_object([]) do |range, merged|
        last = merged.last
        if last && last.end + 1 >= range.begin
          merged[-1] = last.begin..[last.end, range.end].max
        else
          merged << range
        end
      end
    end
  end
end
