# frozen_string_literal: true

module AdventOfCode
  # Day 1: Dusty Shed. A list of container IDs, one per line: multiply the three most common
  # IDs (part one), then the three least common ones (part two). Ties go to the smaller ID.
  # Notes and measurements: docs/day01.md.
  module Day01
    module_function

    # `max_by(3)` / `min_by(3)` keep only three candidates instead of sorting all the IDs. The
    # ID in the key breaks ties in favour of the smaller one: `-id` when the biggest key wins.
    def part_one(input) = product_of_ids(tally(input).max_by(3) { |id, count| [count, -id] })
    def part_two(input) = product_of_ids(tally(input).min_by(3) { |id, count| [count, id] })

    # The first straightforward version: count line by line, sort everything, take three.
    def part_one_naive(input) = naive(input) { |id, count| [-count, id] }
    def part_two_naive(input) = naive(input) { |id, count| [count, id] }

    # How often each ID occurs. `Integer(id, 10)` rather than `to_i`, so a stray word raises
    # instead of counting as ID 0; `split` also skips blank lines and `\r`.
    def tally(input) = input.split.map { |id| Integer(id, 10) }.tally

    # The product of three [id, count] pairs; nil when there are fewer than three distinct IDs.
    def product_of_ids(pairs)
      pairs.map(&:first).inject(:*) if pairs.size == 3
    end

    def naive(input, &key)
      counts = Hash.new(0)
      input.each_line { |line| counts[Integer(line, 10)] += 1 unless line.strip.empty? }
      product_of_ids(counts.sort_by(&key).first(3))
    end
  end
end
