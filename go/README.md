# Advent of Code 2026 – Go

The same puzzles as the Rust and Ruby solutions next door, solved again from scratch in Go
(standard library only). The shared `../data/` holds the inputs, examples and `answers.txt`;
nothing is copied here.

## Setup

Go 1.27.5 (`go.mod`; `mise.toml` pins it for mise):

```sh
mise install            # or put Go 1.27.5 on PATH (go.mod asks for it; the Makefile sets GOTOOLCHAIN=local)
```

No dependencies to download. Unless `GOCACHE`/`GOMODCACHE` are set, the `Makefile` points them
to `go/.cache/` (gitignored), so it also works where the default cache is not writable (a sandbox).

## Commands

Run from `go/`.

| Command | What it does |
|---|---|
| `make check` | before a commit: `gofmt -l`, `go vet`, `go test ./...` and `make bench-check` |
| `go test ./...` | every test, including each day's `TestAcceptedAnswers` (the accepted answers on the real input) |
| `go test ./day01 -v` | one day's tests |
| `go run ./cmd/solve 1` / `make solve` | answers on the real input with timings, checked against `data/answers.txt` (`make solve` = every day) |
| `make bench DAY=01` | `go test -bench` for one day: naive vs reference (`optimised`) vs `best`, ns/op, B/op and allocs/op |
| `make bench-check` | every benchmark once (`-benchtime 1x`): each first checks that its versions agree |
| `make profile DAY=01` | CPU and heap profiles of the benchmarks (`-cpuprofile`, `-memprofile`, kept in `.cache/prof/dayNN/`), summarised by `go tool pprof -top` |
| `make bench-all` | every day's benchmarks one after another, with `uptime` before and after (`COUNT=5` repeats) |
| `make cold` | whole-process time of every part, start-up included (`cmd/cold` runs the built `cmd/solve` `RUNS` times, median and minimum) |
| `make pgo` | profile-guided optimisation: merges every day's CPU profile into `.cache/merged.pgo`, then benchmarks each day with `-pgo=off` and with it |

Benchmarks run on the real input, or on the example when it is missing (CI). Measuring: run
benchmarks one after another on a quiet machine and record the load average (`uptime`) with the
numbers; numbers taken while other work runs are provisional.

The comparison with the other languages: [`../docs/benchmarks.md`](../docs/benchmarks.md).
Community Go solutions compared with ours: [`docs/community.md`](docs/community.md). Lessons
learnt: [`docs/lessons.md`](docs/lessons.md).

## Layout and conventions

- `dayNN/dayNN.go`: `package dayNN` with `PartOne(input string) (T, error)` and `PartTwo`
  (day 12 has only `PartOne`). `T` is `int` (64-bit), or `string` when the answer is not a number.
  - A well-formed input without an answer returns `aoc.ErrNoAnswer`; a malformed one returns an
    error wrapping `aoc.ErrInput` (`aoc.Inputf(...)`), including a number in the text that does
    not fit an `int`; a well-formed one the solution does not handle (a computed value beyond
    `int64`, a search the naive version refuses, a shape outside the day's model) one wrapping
    `aoc.ErrUnsupported` (`aoc.Unsupportedf(...)`, `aoc.ErrOverflow`). Nothing is silently
    wrong: arithmetic that could overflow is either checked (`aoc.Mul`/`Add`/`Sub`) or bounded
    by limits the parser enforces (documented per day).
  - Empty input (the shared rule of every port since 2026-12-19, see
    [`../docs/algorithms.md`](../docs/algorithms.md)): an empty sum is 0 (days 2, 4 and 9 part
    one, day 5's reachable values; day 8's empty password is `""`), a missing required item is
    `aoc.ErrNoAnswer` (fewer than three IDs on day 1, no map on day 3, no barcode in day 4 part
    two, no wiring on day 6, no equation on day 7, no loop in day 9 part two, no region on day 10);
    `aoc.ErrInput` where the input must name required parts (day 8's seed, day 12's room `T`);
    day 11 runs the empty program as the identity. Whitespace around the input, a final newline
    and `\r\n` are tolerated everywhere.
  - Three kinds of version, one each per part at most:
    - **Reference** (`PartOne`/`PartTwo` in `dayNN.go`): since 2026-12-19 one reference algorithm
      per day, shared with the other ports, so that the "same algorithm" benchmark compares
      languages on the same algorithm (`../docs/algorithms.md`); each day's doc says what changed.
      Its sub-benchmark keeps the name `optimised` (the cross-language scripts look for it).
    - **Best** (`PartOneBest`/`PartTwoBest` in `dayNN/best.go`): the port's fastest solution, for
      the "best per language" benchmark: the optimised code from before the reference rewrite
      (commit `90e72ff`), restored with its helpers prefixed `best`; it shares only what is
      unchanged or harmless (day 8's and day 10's parsing and helpers, so day 10's shared
      compartment is now `aoc.ErrUnsupported` there too; day 9 builds its tables without `init()`). The cross-cutting
      restrictions of `docs/algorithms.md` (no dense arrays sized by our input, no `math/big`, …)
      do not apply to it, and it may keep the narrower input contract it had then (each day's doc
      says which). Where best would equal the reference (days 1–4, 6, 7 and 11, day 10 part one) there
      is no best code for that part and the day's doc says best = reference; the old code of days 6
      and 7 was measured and was not faster.
    - **Naive** (`PartOneNaive`/`PartTwoNaive`): the first straightforward version, the oracle that
      tests and benchmarks compare the others with. Parts that already run well under a
      millisecond are not micro-optimised. Exception: day 11 part one is a plain simulation with no
      naive twin.
  - Helpers stay unexported; a day needs nothing outside its package except `internal/aoc`.
- `dayNN/dayNN_test.go`: the examples, edge cases, a seeded random naive == optimised check,
  `TestAcceptedAnswers` and one `Benchmark` per part (day 12 adds `BenchmarkNoExpansion` for its brute-force oracle). The versions of a part are listed once,
  `partOne := aoctest.NaiveAndOptimised(PartOneNaive, PartOne)` (plus
  `partOneAll := partOne.With("best", PartOneBest)` where a day has a best variant), then
  `partOne.Expect(t, input, want)`, `partOne.ExpectErr(t, input, aoc.ErrNoAnswer)`,
  `partOne.Agree(t, input)` and `partOne.Bench(b, aoc.BenchInput(day, 0))` check every version.
  The examples, the edge cases inside best's contract and the benchmarks use the list with best;
  cases where best's older contract differs check it alone (`aoctest.One("best", PartOneBest)`),
  and `TestAcceptedAnswers` checks it as `partP-best` (`aoctest.AnswerNamed`).
  Tests hard-code only example values, never real answers or input fragments.
  Where a naive version cannot finish on the real input (days 10 and 11 part two), it refuses
  with `aoc.ErrUnsupported` beyond a documented size; the real-input benchmark then skips it
  and races it against the optimised version only on the example (CI's `make bench-check`, or
  `AOC_DATA` pointing to a directory with just `examples/`). Day 12 also keeps a cell-by-cell
  `bruteForce` as a test oracle for small sizes.
- `internal/aoc`: data paths (`Input`, `Example`, `BenchInput`, `Answers`), the error kinds
  (`ErrNoAnswer`, `ErrInput`, `ErrUnsupported` with `ErrOverflow`) and overflow-checked
  `Mul`/`Add`/`Sub`. `AOC_DATA` overrides the data directory.
- `internal/aoctest`: the shared assertions above (the first of several versions, the naive one,
  abstains instead of failing when it returns `aoc.ErrUnsupported`, so a naive search that
  refuses the real input does not need special cases), `With` to add a version (best),
  `aoctest.One` for a single version, `RealInput`, `AnswerNamed` for best's accepted-answer
  subtest, and
  `aoctest.Answer`, which checks one part as
  the subtest `TestAcceptedAnswers/partP` and skips it when its input or accepted answer is
  missing (CI has no inputs).
- `cmd/solve`: the one registry of days (a line per day); `-part P` solves one part only.
- `cmd/cold`: runs a command repeatedly and prints its median whole-process time.
- `docs/dayNN.md`: the task in our own words (never the puzzle text), the approach, optimisations
  with measurements (rejected ones too), tests and profiling. `docs/lessons.md`: what Go taught us.

Adding a day touches only `dayNN/`, `docs/dayNN.md` and its line in `cmd/solve`.

## Testing, benchmarking and profiling in Go

- **Tests** are functions `TestXxx(t *testing.T)` in `_test.go` files of the same package, so they
  can call unexported helpers. `go test ./...` compiles and runs every package's tests; `-run`
  picks tests by regular expression, `-v` lists them.
- **Benchmarks** are `BenchmarkXxx(b *testing.B)`; `for b.Loop() { ... }` runs the body until the
  timing is stable (Go 1.24+, it also keeps the compiler from optimising the call away).
  `-bench .` selects them (tests still run unless `-run '^$'`), `-benchmem` / `b.ReportAllocs()`
  adds bytes and allocations per operation, `-count 10` + `benchstat` compares runs statistically.
- **Profiles**: `go test -bench . -cpuprofile cpu.prof -memprofile mem.prof` writes pprof files;
  `go tool pprof -top` lists the hottest functions, `go tool pprof -http :8080 cpu.prof` opens a
  flame graph. `-sample_index alloc_space` ranks by allocated bytes instead of live ones.
