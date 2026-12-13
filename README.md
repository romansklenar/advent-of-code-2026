# 🎄 Advent of Code 2026

Solutions for [Advent of Code 2026](https://adventofcode.com/2026) (12 days, 24 stars) in three
languages, written as an experiment: the same puzzles solved from scratch in Rust, Ruby and Go,
to compare what the algorithm, the language and the compiler each contribute, and how AI agents
handle such a project.

| Language | Directory | Notes |
|---|---|---|
| Rust | [`rust/`](./rust/) | Based on [fspoettel/advent-of-code-rust](https://github.com/fspoettel/advent-of-code-rust); tests, criterion benchmarks, DHAT profiles, naive reference versions. Per-day notes in [`rust/docs/`](./rust/docs/) |
| Ruby | [`ruby/`](./ruby/) | Re-solved from scratch; CRuby + YJIT vs the Spinel AOT compiler. Notes in [`ruby/docs/`](./ruby/docs/) |
| Go | [`go/`](./go/) | Re-solved from scratch, standard library only; naive twins, `go test` benchmarks, pprof, PGO and cold-start runs. Notes in [`go/docs/`](./go/docs/) |

All languages share [`data/`](./data/): the examples are committed, the personal inputs, puzzle
texts and accepted answers are not (AoC asks people not to publish them).

```sh
cd rust && cargo test && cargo solve 01 --release   # Rust
cd ruby && bundle exec rake                          # Ruby
cd go && make check && go run ./cmd/solve 1          # Go
```

## Why

1. **Rust first, to compete and to learn.** The puzzles were solved in Rust each morning for a
   private leaderboard. Every day also got tests, benchmarks and profiling, to learn how that
   is done properly in Rust.
2. **Ruby second, a different philosophy.** Ruby is built for developer happiness. The question
   was what the same puzzles look like when readability comes first. A second question was what
   an ahead-of-time compiler for Ruby ([Spinel](https://github.com/matz/spinel)) changes against
   CRuby with YJIT.
3. **Go third, a data point in between.** A compiled language with a garbage collector and a
   small standard toolchain, written with the same process as Ruby so that the three ports can
   be compared.

The questions behind it: **how much do the algorithm, the language and the compiler each
matter? What does each language cost in code, speed and effort? And how well do AI agents
handle such a project when they write the code under strict rules?** All three ports were
written by AI agents (Claude Code), with a human deciding, reviewing and setting the rules.

## How

The same rules applied to every port:

- **From scratch, not translated.** Each Ruby and Go agent first had to reach the accepted
  answers with its own naive solution. Only then could it read the *docs* of the earlier ports,
  never their code. Each language therefore found its own algorithms, and the three solutions
  check one another.
- **A naive reference twin for every part.** Tests and benchmarks check naive == optimised,
  also on seeded random inputs. CI runs these checks on the examples.
- **An accepted-answers check per language** (`rust/tests/answers.rs`,
  `ruby/test/answers_test.rb`, Go's `TestAcceptedAnswers`). It re-runs every part on the private
  input against the gitignored `data/answers.txt`, so no refactoring can silently change an
  answer.
- **Measure, don't guess.** Every optimisation is recorded with before/after numbers, rejected
  attempts included. The final tables were measured sequentially, with the load average noted.
- **Review, simplify, compare.** Each port went through code review and a simplification pass,
  then a critical comparison with public solutions in the same language, then a readability pass.
- **Privacy.** Puzzle texts, personal inputs and accepted answers are not published. Only the
  puzzle examples are committed (`data/`).

## Results

Warm means one call in a running process; cold means a whole process including start-up. The
numbers are medians on an Apple M4 Pro, measured on 2026-12-12 at load 4–7 (Ruby: on 2026-12-13 at load 3.0–4.1, Spinel
7f5ce427d7); Rust's come from its docs. Each port solves the puzzles with its own algorithms, so a ratio compares whole solutions,
not languages on the same code. Days 7, 10, 11 and 12 differ most
([`go/docs/benchmarks.md`](go/docs/benchmarks.md) explains each).

| | Rust | Go | Ruby (CRuby + YJIT) | Ruby (Spinel AOT) |
|---|---|---|---|---|
| warm, all 23 parts | 22.8 ms | 21.3 ms | 292 ms | 178 ms |
| warm, compared with Rust (same run) | 1× | ≈ 2–3× slower per comparable part (median 2.8×, 1.0–7.1×); about equal in total | 13× slower in total (10–30× per day) | 8× slower in total |
| cold, one process per day (same run) | 90 ms | 95 ms | 980 ms | 247 ms |
| start-up of one process | < 2.5 ms | 3–4 ms | ≈ 26 ms | ≈ 2.4 ms |
| solution files (comments included) | 7,500 lines (tests inline) | 3,954 lines | 1,995 lines | (the Ruby files) |
| dependencies | template + `rustc-hash`, `num-rational` | standard library only | standard library (gems only for tests and tools) | – |

**Rust and Go re-measured in one run** (2026-12-13, 02:20–02:34, Rust at commit 1d13d84 after
its simplification; per day: Rust's criterion `part_one`/`part_two`, then Go's `go test -bench`
on the optimised versions; load 4.4–7.6). Totals: Rust 33.6 ms, Go 32.9 ms, so Go/Rust 0.98 in
total. On the comparable parts (all but days 7, 10, 11 and 12) Go is 1.0–7.1× slower, median
2.8×. Cold, one process per day: Rust 90 ms, Go 95 ms. The absolute numbers of this run are
higher than the evening's for memory-heavy parts in *both* languages: Rust days 9, 10 and 12 by
50–70 %, Go days 1 and 6 by ≈ 1.5×. Rust days 1–6 matched their docs within 1 %. Turning off
Go's GC or limiting it to one core changed nothing, so the cause is the machine (other work
competing for memory, a hypothesis), not the code. Use this run for the ratios and the table
above for absolute numbers.

What each language was best at, and what it cost:

- **Rust:** the fastest code for a given algorithm, but the most code. A comparison with a
  human expert led to dropping hand-written helpers for crates (`rustc-hash`, `num-rational`)
  and removing micro-optimised variants.
- **Go:** close to Rust's speed, explicit errors and a small toolchain. It loses where it uses
  maps and allocations and Rust uses flat arrays.
- **Ruby:** the shortest and most readable code, but 10–30× the run time, and YJIT's quirks
  shape the code. Spinel gains 1.6× warm and 4.0× cold; almost all of the cold gain is
  start-up. All twelve days compile with Spinel unchanged (no workaround
  since 83f314c0a8). The two performance problems we reported upstream, an eager `each_char`
  (≈ 200×) and slow regular expressions (≈ 4.7×), were fixed within a day
  ([matz/spinel#14996](https://github.com/matz/spinel/issues/14996),
  [#14997](https://github.com/matz/spinel/issues/14997)); Spinel is now as fast as CRuby or
  faster on both minimal programs.

**Spinel before and after the fixes.** The table's Ruby columns use Spinel 7f5ce427d7 (CI's
pin), measured on 2026-12-13, 15:35–15:40, at load 3.0–4.1. With f7e6711777 on 2026-12-12 (load
3.9–6.4) Spinel took 203 ms warm and 290 ms cold, CRuby + YJIT 299 ms and 1,076 ms, so Spinel's
gain grew from 1.5× to 1.6× warm and from 3.7× to 4.0× cold. Most of it comes from the regex fix
(days 7, 8 and 11 part one). With the fastest version of each part: 268 vs 165 ms (1.6×).
Details: [`ruby/docs/spinel.md`](ruby/docs/spinel.md).

## What we learnt across the three ports

1. **Algorithm ≫ language > compiler.** A better algorithm gave 1.5–360× (naive → optimised). Switching language
   gave 2–3× (Go vs Rust, per comparable part) to 14× (Ruby vs Go). The compiler gave 1.0–1.6× (Go PGO: nothing in
   total; Spinel: 1.6× warm). Day 11 shows it best: Go went from 440 µs to 51 µs with an idea
   from a community solution, and is now 19× faster than Rust, which uses another algorithm.
2. **Independent solutions are the best test.** Writing each port from scratch produced
   different algorithms (day 11 forwards vs backwards, day 7 as a linear system). Real inputs
   broke promises the puzzle text seemed to make (day 7 repeats names), and every port had to
   validate that rather than trust it.
3. **Correctness pays more than speed.** Naive twins, randomised cross-checks and the
   accepted-answers tests meant no wrong answer was ever submitted. The same machinery
   caught a community idea (day 5's "one BFS for both parts") that worked only by luck on its
   author's input.
4. **Readability usually wins.** In Ruby and Go, the simplification passes replaced
   micro-optimisations with plainer code at a few percent. Faster code stayed only for large,
   measured gains. In Rust, a comparison with a human expert showed that we had over-optimised
   days that run in microseconds.
5. **What you measure decides the answer.** Warm vs cold changes the Ruby/Spinel verdict from
   1.6× to 4.0×. Measurements taken while other work runs are provisional. Allocation counts are
   a steadier signal than time on a busy machine.
6. **Agents work well with a model day and hard rules.** The setup that worked in every port:
   the lead writes day 1 completely, then parallel agents take the remaining days under explicit
   rules (own files only, no git, no submitting, an own naive solution first). Review and
   simplification then run as several independent views. Parallel *sessions* (one per language)
   share one working tree and one branch, so they coordinate shared files by message. A local
   commit can become public through another session's push.

## Outputs

| What | Where |
|---|---|
| Solutions, tests, benchmarks | [`rust/`](rust/), [`ruby/`](ruby/), [`go/`](go/) |
| Per-day notes: the task in our own words, algorithm, measurements, rejected attempts | `rust/docs/dayNN.md`, `ruby/docs/dayNN.md`, `go/docs/dayNN.md` |
| Lessons per language | [`rust/docs/lessons.md`](rust/docs/lessons.md), [`ruby/docs/lessons.md`](ruby/docs/lessons.md), [`go/docs/lessons.md`](go/docs/lessons.md) |
| Benchmark tables | [`rust/docs/benchmarks.md`](rust/docs/benchmarks.md), [`ruby/docs/benchmarks.md`](ruby/docs/benchmarks.md), [`ruby/docs/spinel.md`](ruby/docs/spinel.md) (CRuby vs Spinel), [`go/docs/benchmarks.md`](go/docs/benchmarks.md) (all three languages, warm, cold, PGO) |
| Comparison with community solutions | [`ruby/docs/community.md`](ruby/docs/community.md), [`go/docs/community.md`](go/docs/community.md), [`rust/docs/lessons.md`](rust/docs/lessons.md) §6 (a human Rust expert) |
| Rules for contributors and agents | [`AGENTS.md`](AGENTS.md) |

## Caveats

- One machine, one set of inputs, a busy machine at times. The ratios hold better than the
  absolute numbers.
- The ports differ in algorithms on purpose. This is a comparison of three complete
  solutions, not a language benchmark.
- Rust's numbers come from its own docs, measured before its simplification of 2026-12-13
  (crates instead of hand-written helpers, fewer variants). An A/B measurement of that change
  (alternating runs) found it costs ~0.1 ms in total: day 7 part two 68 → 148 µs, day 11 part
  one 2 → 11 µs, day 2 part two 0.55 → 0.91 µs, the rest unchanged. The warm total therefore
  becomes ≈ 22.9 ms ([`rust/docs/lessons.md`](rust/docs/lessons.md) §6).
