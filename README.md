# 🎄 Advent of Code 2026

Solutions for [Advent of Code 2026](https://adventofcode.com/2026) (12 days, 24 stars) in five
languages, written as an experiment: the same puzzles solved from scratch in Rust, Ruby, Go, Rattle
and Swift, to compare what the algorithm, the language and the compiler each contribute, and how AI
agents handle such a project.

| Language | Directory | Notes |
|---|---|---|
| Rust | [`rust/`](./rust/) | Based on [fspoettel/advent-of-code-rust](https://github.com/fspoettel/advent-of-code-rust); tests, criterion benchmarks, DHAT profiles, naive reference versions. Per-day notes in [`rust/docs/`](./rust/docs/) |
| Ruby | [`ruby/`](./ruby/) | Re-solved from scratch; CRuby + YJIT vs the Spinel AOT compiler. Notes in [`ruby/docs/`](./ruby/docs/) |
| Go | [`go/`](./go/) | Re-solved from scratch, standard library only; naive twins, `go test` benchmarks, pprof, PGO and cold-start runs. Notes in [`go/docs/`](./go/docs/) |
| Rattle | [`rattle/`](./rattle/) | Re-solved from scratch in [Rattle](https://github.com/anthropics/rattle)'s Rust dialect; every day proved safe by the compiler, four days' answers proved correct; built on an x86-64 VM or under Rosetta. Notes in [`rattle/docs/`](./rattle/docs/) |
| Swift | [`swift/`](./swift/) | Re-solved from scratch, standard library only; naive twins, Swift Testing, its own benchmark command. Notes in [`swift/docs/`](./swift/docs/) |

All languages share [`data/`](./data/): the examples are committed, the personal inputs, puzzle
texts and accepted answers are not (AoC asks people not to publish them).

```sh
cd rust && cargo test && cargo solve 01 --release   # Rust
cd ruby && bundle exec rake                          # Ruby
cd go && make check && go run ./cmd/solve 1          # Go
cd rattle && scripts/local.sh                        # Rattle (Docker; proofs: scripts/check.sh on the VM)
cd swift && make check && make solve DAYS=1          # Swift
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
   small standard toolchain, written with the same process as Ruby so that the ports can be
   compared.
4. **Rattle fourth, proofs.** A Rust-like research language whose compiler proves programs safe
   down to the executable and, with contracts, correct. The question was what that costs and buys
   on real puzzles.
5. **Swift fifth, a modern application language.** Compiled and memory-safe like Rust, but with
   reference counting, value types and Unicode-first strings. The question was how readable and how
   fast it is outside apps, with the process of the earlier ports and one agent with a clean context
   per day.

The questions behind it: **how much do the algorithm, the language and the compiler each
matter? What does each language cost in code, speed and effort? And how well do AI agents
handle such a project when they write the code under strict rules?** All five ports were
written by AI agents (Claude Code), with a human deciding, reviewing and setting the rules.

## How

The same rules applied to every port:

- **From scratch, not translated.** Each Ruby, Go, Rattle and Swift agent first had to reach the
  accepted answers with its own solution, never reading the other ports' code. Each language
  therefore found its own algorithms, and the solutions check one another. (The shared reference
  algorithms came later, on purpose, for the same-algorithm benchmark.)
- **Three versions per part where it pays.** The shared reference algorithm (what the
  same-algorithm benchmark times), the port's best variant where it is faster, and a naive twin as
  the oracle. Tests and benchmarks check that they agree, also on seeded random inputs. CI runs
  these checks on the examples.
- **An accepted-answers check per language** (`rust/tests/answers.rs`,
  `ruby/test/answers_test.rb`, Go's `TestAcceptedAnswers`, Swift's `AnswersTests.swift`, Rattle's `scripts/local.sh` and
  `scripts/check.sh`). It re-runs every part on the private input against the gitignored
  `data/answers.txt`, so no refactoring can silently change an answer.
- **Measure, don't guess.** Every optimisation is recorded with before/after numbers, rejected
  attempts included. The final tables were measured sequentially, with the load average noted.
- **Review, simplify, compare.** Each port went through code review and a simplification pass,
  then a critical comparison with public solutions in the same language (Rattle: with the other
  ports), then a readability pass.
- **Privacy.** Puzzle texts, personal inputs and accepted answers are not published. Only the
  puzzle examples are committed (`data/`).

## Results

Every language measured one after another on one quiet x86-64 VM (2026-12-28, load about 1); the
tables, the method and the notes are in [`docs/benchmarks.md`](docs/benchmarks.md). Two
comparisons: **same algorithm** (every port runs the shared reference algorithm of each day,
[`docs/algorithms.md`](docs/algorithms.md)) and **best per language** (each port's fastest
solution).

| warm, all 23 parts | Rust | Go | Swift | Rattle | Ruby (Spinel AOT) | Ruby (CRuby + YJIT) |
|---|---|---|---|---|---|---|
| same algorithm | 65.3 ms | 87.9 ms | 101.1 ms | 48.4 ms | 426 ms | 581 ms |
| best per language | 45.7 ms | 47.8 ms | 69.8 ms | 48.4 ms | 402 ms | 536 ms |
| cold, a typical day (one process) | 1.5–3.5 ms | 2.3–4 ms | 2.5–6 ms | 1–3 ms | – | ≈ 275 ms (with Bundler) |

With the same algorithm, Rattle leads, most likely through its fixed-seed default hasher (Rust's
default hashes with SipHash); with each language's best, Rust, Go and Rattle end up level. Swift
keeps up on the days that compute and falls behind on the days that mostly read text.

## Outputs

| What | Where |
|---|---|
| Solutions, tests, benchmarks | [`rust/`](rust/), [`ruby/`](ruby/), [`go/`](go/), [`rattle/`](rattle/), [`swift/`](swift/) |
| Per-day notes: the task in our own words, algorithm, measurements, rejected attempts | `rust/docs/dayNN.md`, `ruby/docs/dayNN.md`, `go/docs/dayNN.md`, `rattle/docs/dayNN.md`, `swift/docs/dayNN.md` |
| Lessons per language | [`rust/docs/lessons.md`](rust/docs/lessons.md), [`ruby/docs/lessons.md`](ruby/docs/lessons.md), [`go/docs/lessons.md`](go/docs/lessons.md), [`rattle/docs/lessons.md`](rattle/docs/lessons.md), [`swift/docs/lessons.md`](swift/docs/lessons.md) |
| Reference algorithm per day | [`docs/algorithms.md`](docs/algorithms.md) (what every port's `part_one`/`part_two` implements) |
| Benchmark tables | [`docs/benchmarks.md`](docs/benchmarks.md) (same algorithm and best per language, on one machine) |
| Comparison with community solutions | [`ruby/docs/community.md`](ruby/docs/community.md), [`go/docs/community.md`](go/docs/community.md), [`swift/docs/community.md`](swift/docs/community.md), [`rust/docs/lessons.md`](rust/docs/lessons.md) §6 (a human Rust expert) |
| Rules for contributors and agents | [`AGENTS.md`](AGENTS.md) |
| How to add another language, step by step | [`docs/adding-a-language.md`](docs/adding-a-language.md) |

## Caveats

- One machine and one set of inputs: a quiet cloud VM, every language measured one after another.
  The ratios hold better than the absolute numbers.
- The same-algorithm table compares languages on one algorithm per day; the best-per-language
  table compares complete solutions, algorithms included.
- Defaults count: the default hash maps differ (Rattle's uses a fixed seed, Rust's SipHash resists
  crafted keys), and Ruby computes with exact integers where the others use checked 64-bit ones.
