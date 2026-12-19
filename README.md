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
- **Three versions per part where it pays.** The shared reference algorithm (what the
  same-algorithm benchmark times), the port's best variant where it is faster, and a naive twin as
  the oracle. Tests and benchmarks check that they agree, also on seeded random inputs. CI runs
  these checks on the examples.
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

Every language measured one after another on one quiet x86-64 VM (2026-12-19, load about 1); the
tables, the method and the notes are in [`docs/benchmarks.md`](docs/benchmarks.md). Two
comparisons: **same algorithm** (every port runs the shared reference algorithm of each day,
[`docs/algorithms.md`](docs/algorithms.md)) and **best per language** (each port's fastest
solution).

| warm, all 23 parts | Rust | Go | Rattle | Ruby (Spinel AOT) | Ruby (CRuby + YJIT) |
|---|---|---|---|---|---|
| same algorithm | 65.9 ms | 86.4 ms | 48.7 ms | 431 ms | 583 ms |
| best per language | 46.7 ms | 46.3 ms | 48.7 ms | 404 ms | 537 ms |
| cold, a typical day (one process) | 1.5–3.5 ms | 2.3–4 ms | 1–3 ms | – | ≈ 275 ms (with Bundler) |

With the same algorithm, Rattle leads, most likely through its fixed-seed default hasher (Rust's
default hashes with SipHash); with each language's best, Go, Rust and Rattle end up level.

## Outputs

| What | Where |
|---|---|
| Solutions, tests, benchmarks | [`rust/`](rust/), [`ruby/`](ruby/), [`go/`](go/), [`rattle/`](rattle/) |
| Per-day notes: the task in our own words, algorithm, measurements, rejected attempts | `rust/docs/dayNN.md`, `ruby/docs/dayNN.md`, `go/docs/dayNN.md` |
| Lessons per language | [`rust/docs/lessons.md`](rust/docs/lessons.md), [`ruby/docs/lessons.md`](ruby/docs/lessons.md), [`go/docs/lessons.md`](go/docs/lessons.md) |
| Benchmark tables | [`docs/benchmarks.md`](docs/benchmarks.md) (every language on one machine) |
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
