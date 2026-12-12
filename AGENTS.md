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
| `.github/workflows/ci.yml` | One job per language (each with its own `working-directory`), plus Ruby's Spinel job |
| `.assets/` | Images for the READMEs |

A new language goes into its own top-level directory, reads `../data/`, never copies inputs, and
gets its own CI job and an answers check against `data/answers.txt`.

## Rules for every language

- **Never publish puzzle text or inputs** (AoC asks people not to). `data/inputs/`, `data/puzzles/`
  and `data/answers.txt` are gitignored; examples (`data/examples/NN.txt`, `NN-P.txt`) are committed.
- Accepted answers go to `data/answers.txt` (`NN P answer`; the answer is the rest of the line).
  Each language has a test that re-runs every solved part on the real input against this file
  (Rust: `rust/tests/answers.rs`, Ruby: `ruby/test/answers_test.rb`, Go: `TestAcceptedAnswers` in each
  `go/dayNN/dayNN_test.go`) and skips when inputs are missing (CI).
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
the notes are in `ruby/docs/` (`dayNN.md`, `benchmarks.md`, `spinel.md`, `lessons.md`).

- Run from `ruby/` with Ruby 4.0.10 (mise) and `bundle exec`; before declaring work done:
  `bundle exec rake`, `bundle exec rubocop`, `bundle exec rake bench:check`.
- Solution files must stay compilable by Spinel (no requires except `require_relative`, no `eval`,
  dynamic `send`/`define_method`, refinements or `Data`).
- Compare CRuby **with `--yjit`** only, and run benchmarks one after another on a quiet machine;
  record the load average with the numbers.

## Go port (`go/`)

Days 1–12 re-solved from scratch in Go (not translated), standard library only. `go/README.md`
holds the conventions and commands; the notes are in `go/docs/` (`dayNN.md`, `benchmarks.md`,
`community.md`, `lessons.md`).

- Run from `go/` with Go 1.27.5 (`go.mod`, mise); before declaring work done: `make check`
  (gofmt, vet, tests, every benchmark once as a naive == optimised check). The `Makefile` keeps
  `GOCACHE` in `go/.cache/`, as the default cache is not writable in the sandbox.
- Every part returns `(T, error)`: `aoc.ErrNoAnswer`, `aoc.ErrInput` or `aoc.ErrUnsupported`,
  never a silently wrong value; each part has a naive reference twin checked by
  `internal/aoctest` (except day 11 part one, a plain simulation).
- Measure one benchmark after another on a quiet machine and record the load average.

## Rust (`rust/`)

See `rust/AGENTS.md`. Run cargo from `rust/` (`rust/data` is a symlink to `../data`).
