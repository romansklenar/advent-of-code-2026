# frozen_string_literal: true

module AdventOfCode
  # Day 11: Sprawling Warehouse. A one-register program: every line either adds a constant to
  # the accumulator or replaces it with a constant minus the accumulator, optionally only when
  # the accumulator is below or above a threshold. Part one runs it on 2026; part two counts
  # every integer (negative ones too) that the program turns into 2026. Notes and
  # measurements: docs/day11.md.
  #
  # Part two runs the program backwards on sets of integers: a sorted list of disjoint,
  # non-adjacent ranges, starting from the single value 2026. An instruction runs on a
  # half-line and is a bijection there (a shift or a mirror), so every set stays finite.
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
        constant = Integer(added || mirrored, 10)
        return new(mirror, constant) unless comparison

        limit = Integer(threshold, 10)
        comparison == "<" ? new(mirror, constant, :lower, limit - 1) : new(mirror, constant, :upper, limit)
      end

      def initialize(mirror, constant, side = nil, cut = nil)
        @mirror = mirror
        @constant = constant
        @side = side
        @cut = cut
      end

      def run(acc) = runs?(acc) ? apply(acc) : acc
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

      # All sorted `ranges` undone, still sorted: a mirror reverses their order.
      def undo_all(ranges) = mirror ? ranges.reverse.map! { undo_range(it) } : ranges.map { undo_range(it) }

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

    module_function

    def part_one(input) = program(input).reduce(ITEM) { |acc, instruction| instruction.run(acc) }

    # The program run backwards on sets of integers, one `preimage` per instruction.
    def part_two(input)
      program(input).reverse_each.reduce([ITEM..ITEM]) do |ranges, instruction|
        preimage(instruction, ranges)
      end.sum(&:size)
    end

    # The first straightforward version of part two: undo every range of every step on its
    # own (at most two pieces each), then sort the pieces and merge the ones that touch.
    def part_two_naive(input)
      program(input).reverse_each.reduce([ITEM..ITEM]) do |ranges, instruction|
        normalise(ranges.flat_map { instruction.preimage_pieces(it) })
      end.sum(&:size)
    end

    # One instruction per line; blank lines, surrounding spaces and CRLF are ignored.
    def program(input) = input.lines.map(&:strip).reject(&:empty?).map { Instruction.parse(it) }

    # Every value the instruction turns into one of the sorted `ranges`, again sorted. Without a
    # condition, those are the undone ranges. With one, the undone ranges where it runs and the
    # ranges themselves where it does not. The two half-lines do not overlap, so the result is
    # one list up to `cut` and the other from `cut + 1` on, side by side: no sorting and no
    # merging, except at the seam.
    def preimage(instruction, ranges)
      ran = instruction.undo_all(ranges)
      cut = instruction.cut
      case instruction.side
      when :lower then side_by_side(up_to(ran, cut), from(ranges, cut + 1))
      when :upper then side_by_side(up_to(ranges, cut), from(ran, cut + 1))
      else ran
      end
    end

    # The part of sorted `ranges` at or below `cut`; bsearch finds the first range that starts above it.
    def up_to(ranges, cut)
      kept = ranges.first(ranges.bsearch_index { it.begin > cut } || ranges.size)
      last = kept.last
      kept[-1] = last.begin..cut if last && last.end > cut
      kept
    end

    # The part of sorted `ranges` at or above `cut`.
    def from(ranges, cut)
      kept = ranges.drop(ranges.bsearch_index { it.end >= cut } || ranges.size)
      first = kept.first
      kept[0] = cut..first.end if first && first.begin < cut
      kept
    end

    # Two sorted lists, all of `lower` below all of `upper`; ranges meeting at the seam become one.
    # (Empty lists are spotted by a nil `last`/`first`, not `any?`: Spinel's `Array#any?` scans
    # the whole array, which made the naive version 40x slower there, see docs/day11.md.)
    def side_by_side(lower, upper)
      before = lower.last
      after = upper.first
      return lower.concat(upper) unless before && after && before.end + 1 == after.begin

      lower[-1] = before.begin..after.end
      lower.concat(upper.drop(1))
    end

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

    # Speed-first twin of part_two (about 8x faster, docs/day11.md). Two ideas on top of it:
    # - a flat array of bounds, [first0, last0, first1, last1, ...], instead of Range objects:
    #   undoing a step is one `map` over Integers and allocates no Range; the pairs are only
    #   implicit, and an odd index from bsearch means "the cut falls inside a range";
    # - a `Frame`, so that unconditional instructions (half of them) cost nothing.
    def part_two_fast(input)
      bounds = [ITEM, ITEM]
      frame = Frame.new
      program(input).reverse_each do |instruction|
        if instruction.side
          bounds = preimage_fast(frame.translate(instruction), bounds)
        else
          frame = frame.undo(instruction)
        end
      end
      count = 0 # the frame moves the bounds, it does not change the sizes of the ranges
      index = 0
      while index < bounds.size
        count += bounds[index + 1] - bounds[index] + 1
        index += 2
      end
      count
    end

    # `preimage` of a conditional instruction on flat bounds.
    def preimage_fast(instruction, bounds)
      constant = instruction.constant
      cut = instruction.cut
      # A mirror reverses the order, which also swaps each pair back into first, last.
      ran = instruction.mirror ? bounds.map { constant - it }.reverse! : bounds.map { it - constant }
      if instruction.side == :lower
        joined(bounds_up_to(ran, cut), bounds_from(bounds, cut + 1))
      else
        joined(bounds_up_to(bounds, cut), bounds_from(ran, cut + 1))
      end
    end

    # `up_to`, `from` and `side_by_side` on flat bounds.
    def bounds_up_to(bounds, cut)
      index = bounds.bsearch_index { it > cut } || bounds.size
      kept = bounds.first(index)
      index.odd? ? kept << cut : kept
    end

    def bounds_from(bounds, cut)
      index = bounds.bsearch_index { it >= cut } || bounds.size
      kept = bounds.drop(index)
      index.odd? ? kept.unshift(cut) : kept
    end

    def joined(lower, upper)
      before = lower.last
      after = upper.first
      return lower.concat(upper) unless before && after && before + 1 == after

      lower.pop
      lower.concat(upper.drop(1))
    end

    # Only for part_two_fast. Unconditional instructions do not split anything, so the fast
    # version does not move the bounds for them: it only remembers where the stored values
    # really are, value = sign * stored + offset. A conditional instruction is translated into
    # stored coordinates instead, where it is again a shift or a mirror on a half-line.
    class Frame
      attr_reader :sign, :offset

      def initialize(sign = 1, offset = 0)
        @sign = sign
        @offset = offset
      end

      # The frame after undoing an unconditional instruction.
      def undo(instruction)
        constant = instruction.constant
        instruction.mirror ? Frame.new(-sign, constant - offset) : Frame.new(sign, offset - constant)
      end

      # `instruction` as it acts on stored values (s * x + o is the real value): a shift by c
      # shifts them by s * c, a mirror at c mirrors them at s * (c - 2o), and with s = -1 the
      # half-lines swap.
      def translate(instruction)
        mirror = instruction.mirror
        constant = sign * (mirror ? instruction.constant - (2 * offset) : instruction.constant)
        return Instruction.new(mirror, constant, instruction.side, instruction.cut - offset) if sign == 1

        Instruction.new(mirror, constant, instruction.side == :lower ? :upper : :lower, offset - instruction.cut - 1)
      end
    end
  end
end
