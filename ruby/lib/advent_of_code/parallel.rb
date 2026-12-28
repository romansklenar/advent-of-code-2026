# frozen_string_literal: true

require "etc"
require_relative "day10"
require_relative "day12"

module AdventOfCode
  # Parallel variants (`part_N_parallel`) of the two days whose work splits into independent
  # pieces of milliseconds each: every piece runs in its own Ractor, so on its own core. CRuby
  # only: Spinel has no Ractors, so this file stays out of its entries (Rakefile). The other ports
  # are single-threaded, so these variants are a category of their own, never a "best" twin.
  # Measurements: docs/lessons.md, section 9.
  module Parallel
    # How many Ractors a day splits its work into; RACTORS=1 runs the same code on one core.
    WORKERS = Integer(ENV.fetch("RACTORS") { Etc.nprocessors })

    module_function

    # `work` called with each of `items` (and `shared`) in a Ractor of its own; the results in
    # order. The block must not use variables from outside (a Ractor sees only its arguments),
    # and an error raised inside comes back as itself, as if the block had run here.
    def map(items, *shared, &work)
      work = Ractor.make_shareable(work)
      ractors = items.map do |item|
        Ractor.new(work, item, *shared) do |task, *arguments|
          Thread.current.report_on_exception = false # the error is raised again below, not printed
          task.call(*arguments)
        end
      end
      ractors.map(&:value)
    rescue Ractor::RemoteError => e
      raise e.cause, cause: nil
    end

    # `items` cut into at most WORKERS slices of nearly equal size.
    def slices(items) = items.each_slice([items.size.ceildiv(WORKERS), 1].max).to_a
  end

  # Day 10 in parallel (the day itself: day10.rb).
  module Day10
    module_function

    # Part two's best variant with one Ractor per region (a region is solved on its own).
    def part_two_parallel(input)
      answers = Parallel.map(regions(input)) do |rows|
        rooms = Day10.rooms(rows)
        Day10::BroadcastBest.new(rooms).fewest_moves if Day10.sheltered?(rooms)
      end
      answers.reduce { |product, moves| product * moves } unless answers.include?(nil)
    end
  end

  # Day 12 in parallel (the day itself: day12.rb).
  module Day12
    # Shared with the Ractors, so frozen all the way down.
    Ractor.make_shareable(CELLS)
    Ractor.make_shareable(STEP)

    module_function

    # Part one with every level's rooms split among the Ractors: a room's door matrix needs
    # only the level below, which is finished and shared by then.
    def part_one_parallel(input, expansions = EXPANSIONS)
      rooms = Ractor.make_shareable(parse(input))
      matrices = {}
      needed(rooms, expansions + 2).each_with_index do |names, level|
        next if level.zero? # cells, not rooms

        below = Ractor.make_shareable(matrices)
        matrices = Parallel.map(Parallel.slices(names), rooms, level, below) do |slice, all, at, under|
          Day12.doors(all, slice, at, under)
        end.reduce({}, :merge)
      end
      matrices.fetch(START)[LEFT][RIGHT]
    end
  end
end
