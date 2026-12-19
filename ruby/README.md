# Advent of Code 2026 – Ruby

The same puzzles as the Rust solutions in `../rust/`, solved again from scratch in Ruby.
They share `../data/` (inputs, examples, `answers.txt`); nothing is copied here.

## Setup

Ruby 4.0.10 (`.ruby-version`, installed with mise) and gems vendored into `vendor/bundle`:

```sh
export PATH="$HOME/.local/share/mise/installs/ruby/4.0.10/bin:$PATH"   # or let mise activate it
bundle install
```

## Commands

| Command | What it does |
|---|---|
| `bundle exec rake` | all tests, including `test/answers_test.rb` (accepted answers on the real inputs, reference and best) |
| `bundle exec rake test TEST=test/day01_test.rb` | one day's tests |
| `bundle exec rake 'solve[1]'` | both parts on the real input, with timings |
| `bundle exec rake 'bench[1]'` / `rake bench` | benchmark-ips: naive vs optimised (the reference) vs best (checks they agree first) |
| `bundle exec rake bench:check` | only the agreement checks of every benchmark |
| `AOC_DATA=/path/to/data bundle exec rake` | the same with the data from elsewhere, e.g. from a git worktree, whose own `data/inputs/` is empty (inputs are never copied) |
| `bundle exec rake 'profile[1]'` | stackprof (CPU) + memory_profiler (allocations) |
| `bundle exec rake lint` | RuboCop |
| `bundle exec rake spinel:check` / `rake 'spinel:bench[1]'` / `rake 'spinel:cold[1]'` | compile with Spinel; compare answers / warm times / cold whole-process times with CRuby + YJIT ([`docs/spinel.md`](docs/spinel.md)) |

`solve`, `bench` and `profile` run with YJIT; `YJIT=0` turns it off. (Quote `'solve[1]'` in zsh.)

Measuring: compare CRuby **with YJIT** only (also against Spinel), run benchmarks one after another
on a quiet machine, and record the load average (`uptime`) with the numbers. Numbers taken while
other work runs are provisional.

Sequential measurements of every day and a comparison with the Rust solutions:
[`../docs/benchmarks.md`](../docs/benchmarks.md). Lessons learnt: [`docs/lessons.md`](docs/lessons.md).

## Layout and conventions

- `lib/advent_of_code/dayNN.rb`: `module AdventOfCode::DayNN` with `module_function` and
  `part_one(input)` / `part_two(input)`: raw input text in, the answer out (Integer, or String
  when the answer is not a number). nil means well-formed input without an answer (e.g. fewer
  than three IDs on day 1); malformed input raises `ArgumentError` (every day checks its
  format; day 6 tolerates wires listed twice), and well-formed input beyond what a solution
  supports raises its subclass `AdventOfCode::Unsupported` (`lib/advent_of_code/unsupported.rb`):
  a layout outside the model (day 10: robots sharing a room, day 12: a door off the middle of a
  side). Ruby computes exactly, with no 64-bit limit: where the other ports refuse a number
  that overflows their checked 64-bit integers, CRuby goes on with a Bignum (or an exact
  `Rational`, day 7) and gives the exact answer (user decision, 2026-12-19). Spinel has no
  Bignum and raises on Int64 overflow by itself.
  The last day has only `part_one`; the harness asks each module which
  parts it has (`AdventOfCode.parts`).
  Each part has up to three versions, which the harness finds by name (`AdventOfCode.versions`):
  - **reference**, `part_one` / `part_two`: the algorithm the ports share for the
    same-algorithm benchmark ([`../docs/algorithms.md`](../docs/algorithms.md), adopted
    2026-12-19); the benchmarks and the Spinel entries call it "optimised".
  - **best**, `part_one_best` / `part_two_best`: the port's fastest solution, for the
    best-per-language benchmark, where it is faster than the reference (days 3–6 and 8, and day
    10 part two: the code from before the shared reference, the old `_fast` twins on days 3
    and 4). Its helpers carry a `_best` suffix or sit in a nested `Best` module. It reuses the
    reference's parsing and checks where that costs nothing, so it keeps the same contract;
    day 6's keeps the narrower one of its time (it trusts the grid; the test of the grid check
    leaves it out with `best: false`). Without a `_best` method the reference is the best; the
    day's doc says why ("Best variant").
  - **naive**, `part_one_naive` / `part_two_naive`: a straightforward, independent version, the
    test oracle, where there is one (days 1–5 and 7–11; on day 9 a cross-check written
    afterwards). It is not run on the real inputs by the answers test.
  Readability comes first in the reference; speed may cost readability only in a best variant.
  How this compares with other people's Ruby solutions: [`docs/community.md`](docs/community.md).
- `test/dayNN_test.rb`: minitest, `class DayNNTest < AdventOfCode::DayTest` with `day NN`;
  the examples, edge cases and a randomised naive == optimised == best check (seeded `Random`).
  `assert_part 1, expected, input` checks every version of a part, `assert_versions_agree(input)`
  compares them with the naive one, `assert_part_raises 1, input` expects `ArgumentError` (or
  the class given as a third argument, e.g. `AdventOfCode::Unsupported`; `best: false` leaves the
  best variant out).
- `bench/dayNN.rb`: usually one line, `AdventOfCode::Bench.day(NN)` (naive vs optimised vs best
  for every part); a part that needs another input gets it as `Bench.day(NN, 2 => input)`.
  `Bench.compare(title, input, name: callable, ...)` races any other implementations.
- `docs/dayNN.md`: notes: the approach, every optimisation with measurements
  (including rejected ones), tests, profiling, ActiveSupport methods used.
- `spinel/`: `runner.rb` (a gem-free timing loop) and `dayNN.rb` entries generated by
  `rake spinel:entries`, run by both CRuby and the Spinel binary (`bin/spinel_bench`).
- Days are discovered by file name: adding a day touches only its own files (the four above
  plus `spinel/dayNN.rb`, generated by `rake spinel:entries`).

## Spinel

The solutions compile with the [Spinel](https://github.com/matz/spinel) AOT compiler into
native binaries (all twelve days; setup, results and the workarounds: [`docs/spinel.md`](docs/spinel.md)).
Spinel supports a static subset of Ruby, so the files in `lib/advent_of_code/day*.rb`:

- use only `require_relative` for our own code and no stdlib/gem requires, except specific
  `active_support/core_ext/...` files where they really read better (each day's doc lists the
  methods, so a small shim can replace them for Spinel);
- avoid `eval`, `method_missing`, `send`/`define_method` with computed names, refinements;
- prefer `Struct` to `Data`.

In practice no solution needed ActiveSupport: what it used to add for this kind of code is in
core Ruby by now (`sum`, `tally`, `filter_map`, `each_cons`, `min_by(n)`, `Integer#digits`,
`Hash#except`...), and the one candidate measured, `String#blank?` on day 6, was 1.5× slower
than `strip.empty?`. ActiveSupport is used in the harness (`presence`, `blank?`).

Reflection (finding days, `public_send`) lives only in the harness: `lib/advent_of_code.rb`,
`test/`, `bench/`, `bin/`.
