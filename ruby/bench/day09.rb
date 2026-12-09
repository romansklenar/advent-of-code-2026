# frozen_string_literal: true

require_relative "bench_helper"

# Without the real input, the biggest example (10 x 10).
input = AdventOfCode.bench_input(9, 3)
AdventOfCode::Bench.day(9, 1 => input, 2 => input)
