# frozen_string_literal: true

require "active_support/core_ext/object/blank"
require_relative "advent_of_code/unsupported"
require_relative "advent_of_code/parallel"

# Shared plumbing for the Ruby solutions: where the puzzle data lives and how to find a day.
#
# Each day is a module `AdventOfCode::DayNN` in `lib/advent_of_code/dayNN.rb` with
# `part_one(input)` and `part_two(input)` (the last day has only part one): they take the raw
# input text and return the answer (an Integer, or a String when the answer is not a number),
# nil when well-formed input has no answer; malformed input raises ArgumentError, and
# well-formed input beyond what a solution supports its subclass Unsupported (unsupported.rb).
# The solution files themselves stay plain Ruby (see README.md, "Spinel"), so everything
# reflective lives here and in the test, bench and bin harness.
module AdventOfCode
  ROOT = File.expand_path("../..", __dir__)
  # AOC_DATA points elsewhere, e.g. a git worktree at the main checkout's inputs (gitignored, never copied).
  DATA = ENV.fetch("AOC_DATA") { File.join(ROOT, "data") }
  # Part number => solution method (see `versions` for its naive and best twins).
  PARTS = { 1 => :part_one, 2 => :part_two }.freeze

  module_function

  # The day modules that exist, as [day number, module] pairs in day order.
  def days
    Dir[File.join(__dir__, "advent_of_code", "day[0-9][0-9].rb")].map do |path|
      number = File.basename(path, ".rb").delete_prefix("day").to_i
      [number, day(number)]
    end
  end

  def day(number)
    require_relative "advent_of_code/day#{padded(number)}"
    const_get("Day#{padded(number)}")
  end

  # The parts a day solves, as { part number => method name }.
  def parts(solution) = PARTS.select { |_, method| solution.respond_to?(method) }

  # The versions of one part a day has: `part_one` (the shared reference algorithm, timed by the
  # same-algorithm benchmark) and, where the day has them, `part_one_naive` (an independent,
  # simpler cross-check, the test oracle) and `part_one_best` (the port's fastest solution, timed
  # by the best-per-language benchmark; without one, the reference is the best), and on days 10
  # and 12 `part_one_parallel` (Ractors, CRuby only: advent_of_code/parallel.rb).
  def versions(solution, method)
    [method, :"#{method}_naive", :"#{method}_best", :"#{method}_parallel"].select { |name| solution.respond_to?(name) }
  end

  def padded(day) = format("%02d", day)

  # The real puzzle input, or nil when it has not been downloaded (it is gitignored).
  def input(day)
    File.read(input_path(day)).presence if File.exist?(input_path(day))
  end

  def input_path(day) = File.join(DATA, "inputs", "#{padded(day)}.txt")

  # `data/examples/NN.txt`, or `NN-P.txt` for the P-th extra example.
  def example(day, part = nil)
    path = File.join(DATA, "examples", "#{[padded(day), part].compact.join('-')}.txt")
    File.read(path)
  end

  # What benchmarks and profiles run on: the real input when present, else the example (e.g. on a fresh clone).
  def bench_input(day, example_part = nil)
    input(day) || example(day, example_part)
  end

  # Accepted answers from `data/answers.txt` (`NN P answer`, `#` comments), as
  # { [day, part] => "answer" }; empty when the file is missing.
  def answers
    path = File.join(DATA, "answers.txt")
    return {} unless File.exist?(path)

    File.readlines(path, chomp: true).filter_map do |line|
      day, part, answer = line.split(" ", 3)
      next if line.start_with?("#") || answer.blank? # comment, blank or not written down yet

      [[day.to_i, part.to_i], answer.strip]
    end.to_h
  end
end
