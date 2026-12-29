# Advent of Code 2026 – multi-language

AoC 2026 solved in several languages that share one set of puzzle data. AoC 2026 has **12 days**;
day 12 has only part one.

## Layout

| Path | What |
|---|---|
| `data/` | Shared by every language: `examples/` (committed), `inputs/`, `puzzles/`, `answers.txt` (gitignored) |
| `rust/` | Rust solution (Cargo crate from the fspoettel template). Rules: `rust/AGENTS.md` |
| `ruby/` | Ruby port, re-solved from scratch, plus Spinel AOT comparison. Rules: `ruby/README.md` |
| `go/` | Go port, re-solved from scratch (standard library only), plus a PGO and cold-start comparison. Rules: `go/README.md` |
| `swift/` | Swift port, re-solved from scratch (standard library only, no Foundation). Rules: `swift/README.md` |
| `kotlin/` | Kotlin port, re-solved from scratch (common standard library only), on the JVM and as a Kotlin/Native program from the same sources. Rules: `kotlin/README.md` |
| `python/` | Python port, re-solved from scratch (standard library only), on CPython with and without its JIT. Rules: `python/README.md` |
| `elixir/` | Elixir port, re-solved from scratch (standard library of Elixir and Erlang/OTP only). Rules: `elixir/README.md` |
| `elm/` | Elm port, re-solved from scratch (`elm/core` and `elmcraft/core-extra` only), run on Node, also through elm-optimize-level-2. Rules: `elm/README.md` |
| `rattle/` | Rattle port (Rust dialect, standard library only), each day proved safe by the compiler; built on an x86-64 Linux VM or under Rosetta in Docker. Rules: `rattle/README.md` |
| `docs/benchmarks.md` | Every language measured one after another on one quiet x86-64 VM: same algorithm and best per language (warm), whole-process; scripts in `rattle/scripts/bench-*` |
| `docs/algorithms.md` | One reference algorithm per day, used by every port since 2026-12-19, for a same-algorithm benchmark |
| `.github/workflows/ci.yml` | One job per language (each with its own `working-directory`), plus Ruby's Spinel job; Rattle has none (a hosted runner cannot bootstrap its compiler) |

A new language goes into its own top-level directory, reads `../data/`, never copies inputs, and
gets its own CI job (where its toolchain allows) and an answers check against `data/answers.txt`. The whole
process, with a brief for agents, validation and benchmarking: `docs/adding-a-language.md`.

## Rules for every language

- **Never publish puzzle text or inputs** (AoC asks people not to). `data/inputs/`, `data/puzzles/`
  and `data/answers.txt` are gitignored; examples (`data/examples/NN.txt`, `NN-P.txt`) are committed.
- Accepted answers go to `data/answers.txt` (`NN P answer`; the answer is the rest of the line).
  Each language has a test that re-runs every solved part on the real input against this file
  (Rust: `rust/tests/answers.rs`, Ruby: `ruby/test/answers_test.rb`, Go: `TestAcceptedAnswers` in each
  `go/dayNN/dayNN_test.go`, Swift: `swift/Tests/AdventOfCodeTests/AnswersTests.swift`, Kotlin: `acceptedAnswers` in each
  `DayNNTest.kt`, Python: `test_accepted_answers`, which every `python/tests/test_dayNN.py` inherits, Elixir: `Aoc.DayCase`, which every `elixir/test/aoc/dayNN_test.exs` uses, Elm: `testAcceptedAnswers` in `elm/scripts/aoc.js`, part of `make test`) and skips when inputs are missing (CI). Rattle's tests run in Bazel without the
  gitignored inputs, so its check is a script (`rattle/scripts/local.sh`,
  `rattle/scripts/check.sh`) that runs each day on its input and compares on the local machine.
- Session cookie: `~/.adventofcode.session` (chmod 600, never print it). aoc-cli 0.12.0 lives in
  `~/.cargo/bin` and must run outside the Bash sandbox (TLS "certificate was not trusted" inside).
- Always ask the user before submitting an answer.
- Docs are in English: the task in our own words (never the puzzle text), the algorithm, measurements
  and rejected attempts. Docs never quote the accepted answers (nor values that give them away, such
  as their factors); refer to `data/answers.txt` instead (user decision, 2026-12-13). Per language in `<lang>/docs/dayNN.md`, lessons in `<lang>/docs/lessons.md`.
- Commits follow Conventional Commits (`type(scope): subject`); scope a language with its name
  where it is not obvious (e.g. `feat(ruby): …`, `perf(day10): …` for Rust).
- Several agent sessions may work here in parallel (one per language). Stay inside your own
  language directory; coordinate before touching shared files (`data/`, root docs, CI).

## Ruby port (`ruby/`)

Days 1–12 re-solved from scratch in Ruby (not translated from Rust), and compiled with the Spinel
AOT compiler for a CRuby vs Spinel comparison. `ruby/README.md` holds the conventions and commands;
the notes are in `ruby/docs/` (`dayNN.md`, `spinel.md`, `lessons.md`); measurements of every
language are in `docs/benchmarks.md`.

- Run from `ruby/` with Ruby 4.1.0 (mise) and `bundle exec`; before declaring work done:
  `bundle exec rake`, `bundle exec rubocop`, `bundle exec rake bench:check`.
- Solution files must stay compilable by Spinel (no requires except `require_relative`, no `eval`,
  dynamic `send`/`define_method`, refinements or `Data`).
- Compare CRuby **with `--yjit`** only, and run benchmarks one after another on a quiet machine;
  record the load average with the numbers.

## Go port (`go/`)

Days 1–12 re-solved from scratch in Go (not translated), standard library only. `go/README.md`
holds the conventions and commands; the notes are in `go/docs/` (`dayNN.md`, `community.md`,
`lessons.md`).

- Run from `go/` with Go 1.27.5 (`go.mod`, mise); before declaring work done: `make check`
  (gofmt, vet, tests, every benchmark once as a check that naive, reference and best agree). The `Makefile` keeps
  `GOCACHE` in `go/.cache/`, as the default cache is not writable in the sandbox.
- Every part returns `(T, error)`: `aoc.ErrNoAnswer`, `aoc.ErrInput` or `aoc.ErrUnsupported` (`aoc.ErrOverflow` wraps it),
  never a silently wrong value; each part has a naive reference twin checked by
  `internal/aoctest` (except day 11 part one, a plain simulation).
- Measure one benchmark after another on a quiet machine and record the load average.

## Swift port (`swift/`)

Days 1–12 re-solved from scratch in Swift, standard library only (no Foundation). `swift/README.md`
holds the conventions and commands; the notes are in `swift/docs/` (`dayNN.md`, `community.md`,
`lessons.md`).

- Run from `swift/` with Swift 6.4 (on macOS the Command Line Tools are enough); before declaring work
  done: `make check` (lint, tests, every version agrees). SwiftPM does not build in the Bash sandbox.
- A solution throws `AoCError` and never traps on an input: overflow and a bad index stop the whole
  process in Swift, so use the checked `adding`, `subtracting` and `multiplied(by:)`.
- Parse `utf8`, not `Character`s; measure on a quiet machine and record the load average.

## Kotlin port (`kotlin/`)

Days 1–12 re-solved from scratch in Kotlin, common standard library only (no `java.*`), so that the same sources run on
the JVM and as a Kotlin/Native program. `kotlin/README.md` holds the conventions and commands; the notes are in
`kotlin/docs/` (`dayNN.md`, `community.md`, `lessons.md`).

- Run from `kotlin/` after `scripts/toolchain.sh`, which installs the JDK, Gradle and ktlint into the gitignored
  `kotlin/.toolchain/` only (with mise). Before declaring work done: `make check` (lint, tests, every version agrees).
  Gradle does not run in the Bash sandbox.
- A solution throws `AocException` (`noAnswer`, `malformed`, `unsupported`) and nothing else. Integers wrap around
  silently in Kotlin: compute in `Long` and use `plusExact`, `minusExact` and `timesExact` where input values can overflow.
- Report warm and cold times separately: the JVM needs seconds to warm up. `make bench` runs every version in a process
  of its own and states the warm-up. Kotlin/Native is built and measured on the benchmark VM only.

## Python port (`python/`)

Days 1–12 re-solved from scratch in Python 3.15, standard library only. `python/README.md` holds the conventions and
commands; the notes are in `python/docs/` (`dayNN.md`, `community.md`, `lessons.md`).

- Run from `python/` after `scripts/toolchain.sh`, which installs Python, ruff and mypy into the gitignored
  `python/.toolchain/` only (with mise). Before declaring work done: `make check` (lint, types, tests, every version
  agrees). Everything but the installation runs in the Bash sandbox.
- A solution raises `NoAnswer`, `Malformed` or `Unsupported` and nothing else. Integers are exact, with no 64-bit limit
  (user decision, 2026-12-28); so limit what can grow in time or memory.
- Read text with `aoc/text.py`, not with `split()`, `strip()` or `int()`, which accept more than the puzzles mean.
- A best version only where the reference takes over 10 ms and it is at least twice as fast. `make bench` runs every
  version in a process of its own and says whether the JIT is on (`PYTHON_JIT=1`).

## Elixir port (`elixir/`)

Days 1–12 re-solved from scratch in Elixir 1.20 on Erlang/OTP 29, without packages from Hex. `elixir/README.md` holds the
conventions and commands; the notes are in `elixir/docs/` (`dayNN.md`, `community.md`, `lessons.md`).

- Run from `elixir/` after `scripts/toolchain.sh`, which installs Erlang and Elixir into the gitignored
  `elixir/.toolchain/` only (with mise). Before declaring work done: `make check` (lint, tests, every version agrees).
  Everything but the installation runs in the Bash sandbox, as the `Makefile` turns off Mix's lock.
- A solution returns `{:ok, answer}` or `{:error, :no_answer | :malformed | :unsupported}` and never raises on an input.
  Integers are exact, with no 64-bit limit (user decision, 2026-12-28); so limit what can grow in time or memory.
- The reference keeps `Map` and `MapSet`, also where other ports have an array; `:atomics` and tuples only in a best
  version. Up to 32 keys a map iterates in ascending order, which hides a missing tie-break: test with more.

## Elm port (`elm/`)

Days 1–12 re-solved from scratch in Elm 0.19.3 with `elm/core` and `elmcraft/core-extra` only, run on Node 26.
`elm/README.md` holds the conventions and commands; the notes are in `elm/docs/` (`dayNN.md`, `community.md`, `lessons.md`).

- Run from `elm/` after `scripts/toolchain.sh`, which installs Node and the Elm tools into the gitignored `elm/.toolchain/`
  only (with mise and npm). Before declaring work done: `make check` (lint, tests, every version agrees). Everything but
  the installation runs in the Bash sandbox.
- A solution returns `Err NoAnswer`, `Err Malformed` or `Err Unsupported` and never crashes: no `modBy 0`, and only direct
  tail calls where the depth depends on the input.
- Integers are exact only up to 2⁵³ − 1 and round silently beyond: use `Checked`, and `Text.toNumber` for reading. `//` and
  `Bitwise` keep 32 bits. If a real input should need more, ask the user instead of working around it.
- A best version only where the reference takes over 10 ms and it is at least twice as fast.

## Rattle port (`rattle/`)

Days 1–12 re-solved from scratch in Rattle's Rust dialect (`#![dialect(Rust)]`), where the compiler
proves each program safe. Rattle runs only on x86-64 Linux with AVX2 and has no releases, so its
compiler is bootstrapped on a VM (`rattle/scripts/vm-setup.sh`, hours). `rattle/README.md` holds the
conventions and commands; the notes are in `rattle/docs/` (`dayNN.md`, `lessons.md`).

- Run from `rattle/`. Quick logic check: `scripts/rustc-check.sh` (plain rustc, tests and answers).
  Everyday loop: `scripts/local.sh` (the real compiler without proofs, x86-64 Docker under Rosetta,
  after `scripts/fetch-toolchain.sh`). Before declaring work done: `scripts/check.sh` on the VM
  (proofs, verdicts, tests and answers).
- `rattle/vm.env` (gitignored) names the VM. Never commit cloud project names or ids. The inputs go
  to the VM; `data/answers.txt` and the puzzle texts never do.
- One clear solution per part, no naive twin; days whose answers are proved correct keep their
  contracts in plain Rattle (`specs/`, `proofs/` in AnTT).
- Before writing plain Rattle with contracts or AnTT proofs, read the upstream skills in
  `.claude/skills/rattle/` (with `references/errors.md` and `references/large.md`) and
  `.claude/skills/antt/`; Claude Code loads them for this project.

## Rust (`rust/`)

See `rust/AGENTS.md`. Run cargo from `rust/` (`rust/data` is a symlink to `../data`).
