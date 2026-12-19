# frozen_string_literal: true

require "benchmark/ips"
require_relative "../lib/advent_of_code"

module AdventOfCode
  module Bench
    module_function

    # Races every version of every part of a day: the reference ("optimised", the name the
    # benchmark scripts look for) and, where the day has them, its naive and best twins.
    # `inputs` maps a part number to its input when a part needs a different one.
    #
    #   AdventOfCode::Bench.day(4, 2 => AdventOfCode.bench_input(4, 2))
    def day(number, inputs = {})
      solution = AdventOfCode.day(number)
      AdventOfCode.parts(solution).each do |part, method|
        input = inputs.fetch(part) { AdventOfCode.bench_input(number) }
        implementations = AdventOfCode.versions(solution, method).to_h do |name|
          [name.to_s.delete_prefix("#{method}_").sub(method.to_s, "optimised").to_sym, solution.method(name)]
        end
        compare("part #{part}", input, **implementations)
      end
    end

    # Checks that every implementation agrees on `input`, then races them with benchmark-ips.
    # Set QUICK=1 (as `rake bench:check` does) to only run the agreement check.
    def compare(title, input, **implementations)
      results = implementations.transform_values { |solve| solve.call(input) }
      raise "#{title}: implementations disagree: #{results.inspect}" unless results.values.uniq.size == 1

      puts "#{title}: #{results.values.first.inspect} (all #{results.size} agree)"
      warn "#{title}: every implementation returns nil, the timing measures nothing" if results.values.first.nil?
      return if ENV["QUICK"]

      Benchmark.ips do |x|
        x.config(warmup: 1, time: 3)
        implementations.each { |name, solve| x.report("#{title} #{name}") { solve.call(input) } }
        x.compare!
      end
    end
  end
end
