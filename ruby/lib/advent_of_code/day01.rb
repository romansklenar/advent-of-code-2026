# frozen_string_literal: true

module AdventOfCode
  # Day 1: Dusty Shed. A list of container IDs, one per line: multiply the three most common
  # IDs (part one), then the three least common ones (part two). Ties go to the smaller ID.
  # Notes and measurements: docs/day01.md.
  module Day01
    # part_*_fast counts in an Array only up to this many slots per ID, else in a Hash (`tally`),
    # so huge or scattered IDs cost no more memory than in the readable version.
    DENSE_SLOTS_PER_ID = 4

    module_function

    def part_one(input) = product_of_first_three(ranking(input) { |id, count| [-count, id] })
    def part_two(input) = product_of_first_three(ranking(input) { |id, count| [count, id] })

    # The first straightforward version: tally, sort everything, take three.
    def part_one_naive(input) = naive(input) { |id, count| [-count, id] }
    def part_two_naive(input) = naive(input) { |id, count| [count, id] }

    # The three best [id, count] pairs by the given sort key. `min_by(3)` keeps only three
    # candidates instead of sorting all of them.
    def ranking(input, &key) = tally(input).min_by(3, &key)

    # How often each ID occurs. `String#split` + `Array#tally` run in C: faster than a
    # `scan`/`each_line` loop in Ruby, see docs/day01.md. `Integer(id, 10)` rather than
    # `to_i`, so a stray word raises instead of counting as ID 0.
    def tally(input) = input.split.map! { |id| Integer(id, 10) }.tally

    def product_of_first_three(pairs)
      pairs.map(&:first).inject(:*) if pairs.size == 3
    end

    # Speed-first twins of part_one / part_two (about 1.5x faster on the real input, see
    # docs/day01.md): the same answers, but counted in an Array and ranked by plain Integers.
    def part_one_fast(input) = fast_product(input, -1)
    def part_two_fast(input) = fast_product(input, 1)

    # Each distinct ID gets one Integer sort key, `sign * count * span + offset` with
    # `offset = id - min` in 0...span: ordering by it is ordering by [sign * count, id], without
    # allocating a pair per ID, and `key % span` gives the offset back.
    def fast_product(input, sign)
      ids = input.split.map! { |id| Integer(id, 10) }
      return if ids.empty?

      min, max = ids.minmax
      span = max - min + 1
      dense = span <= DENSE_SLOTS_PER_ID * ids.size
      keys = dense ? dense_keys(ids, min, span, sign) : sparse_keys(ids, min, span, sign)
      best = keys.min(3)
      best.inject(1) { |product, key| product * ((key % span) + min) } if best.size == 3
    end

    # Counting in an Array indexed by offset: with YJIT a `while` loop beats `tally` (C, but hashing).
    def dense_keys(ids, min, span, sign)
      counts = Array.new(span, 0)
      index = 0
      while index < ids.size
        counts[ids[index] - min] += 1
        index += 1
      end
      keys = []
      offset = 0
      while offset < span
        count = counts[offset]
        keys << ((sign * count * span) + offset) if count.positive?
        offset += 1
      end
      keys
    end

    def sparse_keys(ids, min, span, sign)
      ids.tally.map { |id, count| (sign * count * span) + id - min }
    end

    def naive(input, &key)
      counts = Hash.new(0)
      input.each_line { |line| counts[Integer(line, 10)] += 1 unless line.strip.empty? }
      product_of_first_three(counts.sort_by(&key).first(3))
    end
  end
end
