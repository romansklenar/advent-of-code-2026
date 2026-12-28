# Advent of Code 2026 – Elixir

The same puzzles as the other ports next door, solved again from scratch in Elixir with nothing but its standard
library and Erlang/OTP. The shared `../data/` holds the inputs, examples and `answers.txt`; nothing is copied here.
Lessons learnt: [`docs/lessons.md`](docs/lessons.md); public Elixir solutions compared with ours:
[`docs/community.md`](docs/community.md).

## Setup

```sh
scripts/toolchain.sh    # Erlang/OTP 29 and Elixir 1.20 (mise.toml) into .toolchain/; needs mise
```

Everything stays in `elixir/.toolchain/` (gitignored, about 0.2 GB): delete that directory to uninstall it all. Without
it the `Makefile` uses the tools on `PATH`. No packages from Hex.

Mix guards its build with a lock that needs a local port, which Claude Code's Bash sandbox forbids. The `Makefile`
turns the lock off, so everything runs inside the sandbox; Mix then warns that it "failed to subscribe", which is
harmless. Do not run `make` twice at once in one directory.

## Commands

Run from `elixir/`.

| Command | What it does |
|---|---|
| `make check` | before a commit: lint, every test, and the check that all versions agree |
| `make test FILTER=day01` | one day's tests with its accepted answers (without `FILTER`: all) |
| `make solve DAYS="1 7"` | answers on the real input with the time of this first call, checked against `data/answers.txt` |
| `make bench DAYS=1` | warm time of one call of every version, each in a virtual machine of its own |
| `make bench-check` | no timing: every version gives the same answer (it says where the naive one refuses the input) |
| `make format` | `mix format` |

`make build` writes one file, the escript `_build/aoc`, which needs only Erlang to run; without arguments it lists its
commands, among them `solve --startup`, which measures the start alone. `scripts/bench.sh --no-naive` leaves the naive
versions out. An escript because it starts faster than `mix run` or a release.

**What `bench` measures.** Erlang compiles a module to machine code when it loads it, so there is no long warm-up as on
the JVM. The rule is the same as there: a call repeats in rounds of half a second until five in a row agree within 3 %
(20 s at most, else the line says `NOT STEADY`). Then comes the measurement of the other ports: the median of 21 samples
of at least 10 ms, 5 samples for calls over 100 ms. Each sample runs in a new Erlang process with a small heap. The line
also gives the length of the warm-up, the processor time per elapsed time, and the very first call, which includes
loading the day's code.

Benchmark one thing after another on a quiet machine and record the load average (`uptime`).

## Layout and conventions

- `lib/aoc/dayNN.ex`, module `Aoc.DayNN`: `day/0` lists the parts and their versions; one function per version, from the
  input text to `{:ok, answer}` or `{:error, kind}`. A limit that tests lower is a second parameter with a default.
  Everything else is private, or public with `@doc false` where the best version or a test needs it.
- Up to three versions of a part:
  - **naive** (`part_one_naive`): the first straightforward solution, the oracle for tests. It may refuse an input that
    would take it too long as `:unsupported`; its bound is `@naive_limit`.
  - **reference** (`part_one`): the algorithm every port shares, `../docs/algorithms.md`.
  - **best** (`part_one` in `Aoc.DayNN.Best`, `lib/aoc/dayNN/best.ex`): only where it is at least 1.5× faster than the
    reference on a part that takes over about a millisecond. Otherwise best = reference.
- Days 10 and 12 also have a **parallel** version (`lib/aoc/parallel.ex`): the best one with its independent pieces on
  several cores. It is not a fourth candidate for the tables of `../docs/benchmarks.md`, where every language uses one core.
- Order of a file: `day/0`, constants, naive, reference, helpers, parser.
- Readability comes before speed; parts well under a millisecond are not tuned.
- **Errors are values:** `:no_answer`, `:malformed` or `:unsupported` (`t:Aoc.error_kind/0`). A solution never raises on
  an input. `with` passes errors on; `Aoc.Result.check/2` turns a condition into a step of it, and `map/2` and
  `reduce/3` do the same for collections.
- **Integers are exact**, as in Ruby: a large number is no error, also where the other ports refuse it. Beyond a million
  digits the virtual machine raises `SystemLimitError`; `Aoc.Part` turns that into `:unsupported`, so solutions ignore
  it.
- No `rescue` in a solution. `Aoc.Text.to_number/1` has the only one, for speed.
- Read words with `Aoc.Text.words/1` and `lines_of_words/1`, numbers with `to_number/1`, which also accepts a sign
  (`+7`); other text by matching on the binary. No regular expressions, no `String.split/1` or `String.trim/1`, which
  know Unicode.
- `Map` and `MapSet` in the reference, also where other ports have an array. Their order is not defined: neither a
  result nor the amount of work may depend on it. Up to 32 keys a map happens to iterate in ascending order, which hides
  such a mistake: test with more.
- All other solutions run in one process: no `Task`, no `spawn`, no state left behind (`:ets`, process dictionary).
- `test/aoc/dayNN_test.exs`: the examples, edge cases and random inputs on which the versions must agree. `use
  Aoc.DayCase` adds the accepted answers on the real input, except for naive versions that refuse it, and the same
  random numbers in every run. `assert_agreement` also passes when all versions refuse, so test limits with fixed
  answers.
- `docs/dayNN.md`: the task in our own words, the solution, measurements, rejected attempts.
