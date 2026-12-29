# 🎄 Advent of Code 2026

Solutions for [Advent of Code 2026](https://adventofcode.com/2026) (12 days, 24 stars) in nine
languages, written as an experiment: the same puzzles solved from scratch in Rust, Ruby, Go, Rattle,
Swift, Kotlin, Python, Elixir and Elm, to compare what the algorithm, the language and the compiler each contribute, and how AI
agents handle such a project.

| Language | Directory | Notes |
|---|---|---|
| Rust | [`rust/`](./rust/) | Based on [fspoettel/advent-of-code-rust](https://github.com/fspoettel/advent-of-code-rust); tests, criterion benchmarks, DHAT profiles, naive reference versions. Per-day notes in [`rust/docs/`](./rust/docs/) |
| Ruby | [`ruby/`](./ruby/) | Re-solved from scratch; CRuby + YJIT vs the Spinel AOT compiler. Notes in [`ruby/docs/`](./ruby/docs/) |
| Go | [`go/`](./go/) | Re-solved from scratch, standard library only; naive twins, `go test` benchmarks, pprof, PGO and cold-start runs. Notes in [`go/docs/`](./go/docs/) |
| Rattle | [`rattle/`](./rattle/) | Re-solved from scratch in [Rattle](https://github.com/anthropics/rattle)'s Rust dialect; every day proved safe by the compiler, four days' answers proved correct; built on an x86-64 VM or under Rosetta. Notes in [`rattle/docs/`](./rattle/docs/) |
| Swift | [`swift/`](./swift/) | Re-solved from scratch, standard library only; naive twins, Swift Testing, its own benchmark command. Notes in [`swift/docs/`](./swift/docs/) |
| Kotlin | [`kotlin/`](./kotlin/) | Re-solved from scratch, common standard library only; the same sources on the JVM and as a Kotlin/Native program; naive twins, its own benchmark with a stated warm-up. Notes in [`kotlin/docs/`](./kotlin/docs/) |
| Python | [`python/`](./python/) | Re-solved from scratch, standard library only, exact integers; naive twins, strict types, its own benchmark, with and without CPython's JIT. Notes in [`python/docs/`](./python/docs/) |
| Elixir | [`elixir/`](./elixir/) | Re-solved from scratch, standard library of Elixir and Erlang/OTP only, exact integers; naive twins, its own benchmark. Notes in [`elixir/docs/`](./elixir/docs/) |
| Elm | [`elm/`](./elm/) | Re-solved from scratch, `elm/core` and `elmcraft/core-extra` only, no crash on any input; run on Node, also through elm-optimize-level-2; naive twins, its own test runner and benchmark. Notes in [`elm/docs/`](./elm/docs/) |

All languages share [`data/`](./data/): the examples are committed, the personal inputs, puzzle
texts and accepted answers are not (AoC asks people not to publish them).

```sh
cd rust && cargo test && cargo solve 01 --release   # Rust
cd ruby && bundle exec rake                          # Ruby
cd go && make check && go run ./cmd/solve 1          # Go
cd rattle && scripts/local.sh                        # Rattle (Docker; proofs: scripts/check.sh on the VM)
cd swift && make check && make solve DAYS=1          # Swift
cd kotlin && scripts/toolchain.sh && make check       # Kotlin (JDK and Gradle into kotlin/.toolchain, with mise)
cd python && scripts/toolchain.sh && make check       # Python (Python, ruff and mypy into python/.toolchain, with mise)
cd elixir && scripts/toolchain.sh && make check       # Elixir (Erlang and Elixir into elixir/.toolchain, with mise)
cd elm && scripts/toolchain.sh && make check          # Elm (Node, Elm and elm-format into elm/.toolchain, with mise)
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
6. **Kotlin sixth, a language on a virtual machine.** The code starts slowly and is compiled while it runs. The
   questions were what the warm-up costs, how fast it gets, and what the same sources do as an ahead-of-time
   compiled Kotlin/Native program.
7. **Python seventh, the language most people solve these puzzles in.** Interpreted, with exact integers and a large
   standard library. The questions were how far good library functions carry an interpreter, and what the experimental
   JIT of CPython adds.
8. **Elixir eighth, a functional language on Erlang's virtual machine.** Data never changes, integers are exact and a
   failure is a value. The questions were what immutable maps cost in searches that change their state all the time, and
   how the puzzles read as patterns and recursion.
9. **Elm ninth, a small language for web pages.** Purely functional, compiled to JavaScript, and known for programs that
   do not crash. The questions were whether that promise holds for puzzle solvers, and what a language without mutable
   arrays, hash maps and 64-bit integers costs on V8.

The questions behind it: **how much do the algorithm, the language and the compiler each
matter? What does each language cost in code, speed and effort? And how well do AI agents
handle such a project when they write the code under strict rules?** All nine ports were
written by AI agents (Claude Code), with a human deciding, reviewing and setting the rules.

## How

The same rules applied to every port:

- **From scratch, not translated.** Each Ruby, Go, Rattle, Swift, Kotlin, Python, Elixir and Elm agent first had to reach the
  accepted answers with its own solution, never reading the other ports' code. Each language
  therefore found its own algorithms, and the solutions check one another. (The shared reference
  algorithms came later, on purpose, for the same-algorithm benchmark.)
- **Three versions per part where it pays.** The shared reference algorithm (what the
  same-algorithm benchmark times), the port's best variant where it is faster, and a naive twin as
  the oracle. Tests and benchmarks check that they agree, also on seeded random inputs. CI runs
  these checks on the examples.
- **An accepted-answers check per language** (`rust/tests/answers.rs`,
  `ruby/test/answers_test.rb`, Go's `TestAcceptedAnswers`, Swift's `AnswersTests.swift`, Kotlin's `acceptedAnswers`, Python's `test_accepted_answers`, Elixir's `Aoc.DayCase`, Elm's `make test`, Rattle's `scripts/local.sh` and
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

Every language measured one after another on one quiet x86-64 VM (2026-12-29, load about 1); the
tables, the method and the notes are in [`docs/benchmarks.md`](docs/benchmarks.md). Two
comparisons: **same algorithm** (every port runs the shared reference algorithm of each day,
[`docs/algorithms.md`](docs/algorithms.md)) and **best per language** (each port's fastest
solution).

| warm, all 23 parts | Same algorithm | Best per language | Cold, a typical day (one process)¹ |
|---|---|---|---|
| Rattle | 48.2 ms | 48.2 ms | 1–3 ms |
| Rust | 65.6 ms | 45.7 ms | 1.3–3.5 ms |
| Go | 85.1 ms | 46.5 ms | 2–4 ms |
| Swift | 101 ms | 69.7 ms | 2.5–6.5 ms |
| Kotlin (JVM) | 120 ms | 52.6 ms | 137–165 ms (45–72 ms with an AOT cache) |
| Kotlin/Native | 275 ms | 120 ms | 3–17 ms |
| Ruby (Spinel AOT) | 444 ms | 415 ms | – |
| Ruby (CRuby + YJIT) | 606 ms | 561 ms | 234–267 ms (with Bundler) |
| Elixir | 763 ms | 390 ms | 225–247 ms |
| Python (CPython) | 1,459 ms | 498 ms | –² |
| Python + JIT | 1,413 ms | 502 ms | –² |
| Elm (Node)³ | 2,880 ms | 1,279 ms | 55–101 ms |
| Elm + elm-optimize-level-2³ | 2,374 ms | 974 ms | – |

¹ Days 1 to 8 and 11; the searches of days 9, 10 and 12 take longer.  
² To be measured again: the first measurement was wrong, see [`docs/benchmarks.md`](docs/benchmarks.md).  
³ Measured alone, later on the same day, on a new VM of the same type.

With the same algorithm, Rattle leads, most likely through its fixed-seed default hasher (Rust's default hashes with
SipHash); with each language's best, Rust, Go, Rattle and Kotlin on the JVM end up close. Swift keeps up on the days that
compute and falls behind on the days that mostly read text. Kotlin needs seconds to warm up and is then close to Swift; as a
native program it starts in 2 ms instead of 69, but computes 2.3× slower.

Among the others three days decide: 9, 10 and 12, which search and change a large state. Without them Ruby, Elixir, Elm and
Python take 51 to 84 ms, on them immutable maps (Elixir) and trees instead of hash maps (Elm) cost the most. CPython's JIT
gains 3 %.

## Outputs

| What | Where |
|---|---|
| Solutions, tests, benchmarks | [`rust/`](rust/), [`ruby/`](ruby/), [`go/`](go/), [`rattle/`](rattle/), [`swift/`](swift/), [`kotlin/`](kotlin/), [`python/`](python/), [`elixir/`](elixir/), [`elm/`](elm/) |
| Per-day notes: the task in our own words, algorithm, measurements, rejected attempts | `rust/docs/dayNN.md`, `ruby/docs/dayNN.md`, `go/docs/dayNN.md`, `rattle/docs/dayNN.md`, `swift/docs/dayNN.md`, `kotlin/docs/dayNN.md`, `python/docs/dayNN.md`, `elixir/docs/dayNN.md`, `elm/docs/dayNN.md` |
| Lessons per language | [`rust/docs/lessons.md`](rust/docs/lessons.md), [`ruby/docs/lessons.md`](ruby/docs/lessons.md), [`go/docs/lessons.md`](go/docs/lessons.md), [`rattle/docs/lessons.md`](rattle/docs/lessons.md), [`swift/docs/lessons.md`](swift/docs/lessons.md), [`kotlin/docs/lessons.md`](kotlin/docs/lessons.md), [`python/docs/lessons.md`](python/docs/lessons.md), [`elixir/docs/lessons.md`](elixir/docs/lessons.md), [`elm/docs/lessons.md`](elm/docs/lessons.md) |
| Reference algorithm per day | [`docs/algorithms.md`](docs/algorithms.md) (what every port's `part_one`/`part_two` implements) |
| Benchmark tables | [`docs/benchmarks.md`](docs/benchmarks.md) (same algorithm and best per language, on one machine) |
| Comparison with community solutions | [`ruby/docs/community.md`](ruby/docs/community.md), [`go/docs/community.md`](go/docs/community.md), [`swift/docs/community.md`](swift/docs/community.md), [`kotlin/docs/community.md`](kotlin/docs/community.md), [`python/docs/community.md`](python/docs/community.md), [`elixir/docs/community.md`](elixir/docs/community.md), [`elm/docs/community.md`](elm/docs/community.md), [`rust/docs/lessons.md`](rust/docs/lessons.md) §6 (a human Rust expert) |
| Rules for contributors and agents | [`AGENTS.md`](AGENTS.md) |
| How to add another language, step by step | [`docs/adding-a-language.md`](docs/adding-a-language.md) |

## Caveats

- One machine and one set of inputs: a quiet cloud VM, every language measured one after another.
  The ratios hold better than the absolute numbers.
- The same-algorithm table compares languages on one algorithm per day; the best-per-language
  table compares complete solutions, algorithms included.
- Defaults count: the default hash maps differ (Rattle's uses a fixed seed, Rust's SipHash resists
  crafted keys), and Ruby, Python and Elixir compute with exact integers where the others use checked 64-bit ones. Elm has trees instead of
  hash maps, and integers up to 2⁵³ − 1.
