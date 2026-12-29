# Advent of Code 2026 – Elm

The same puzzles as the other ports next door, solved again from scratch in Elm with `elm/core` and
[`elmcraft/core-extra`](https://package.elm-lang.org/packages/elmcraft/core-extra/latest/). The shared
`../data/` holds the inputs, examples and `answers.txt`; nothing is copied here.

## Setup

```sh
scripts/toolchain.sh    # Node 26 (mise.toml), Elm 0.19.3 and its tools (tools/package-lock.json) into .toolchain/; needs mise
```

Everything stays in `elm/.toolchain/` (gitignored, about 0.4 GB): delete that directory to uninstall it all. Without it
the `Makefile` uses the tools on `PATH`. Elm fetches its packages at the first `make`. In Claude Code's Bash sandbox
everything runs except the installation.

## Commands

Run from `elm/`. In a git worktree, whose own `data/` has no inputs, set `AOC_DATA=/path/to/data`.

| Command | What it does |
|---|---|
| `make check` | before a commit: elm-format, every test, and the check that all versions agree |
| `make test FILTER=day01` | one day's tests with its accepted answers (without `FILTER`: all) |
| `make solve DAYS="1 7"` | answers on the real input, checked against `data/answers.txt`, with the time of this one call |
| `make bench DAYS=1` | warm time of one call of every version, each in a process of its own |
| `make bench-check` | no timing: every version gives the same answer (it says where the naive one refuses the input) |
| `make build-o2` | the same sources with elm-optimize-level-2; `AOC_PROGRAM=build/aoc-o2.js make bench` runs that program |
| `make lint`, `make format` | elm-format: only check, or rewrite in place |

`scripts/aoc.js` lists the commands of the program itself, among them `solve --startup`, which measures the start alone,
and `bench --no-naive`.

**How it runs.** Elm cannot read files or the clock. `src/Main.elm` is a `Platform.worker` that solves the text it is
given; `scripts/aoc.js` reads the files, measures the time and starts processes, and knows nothing about the puzzles.
Everything is compiled with `--optimize`, the tests too. `tests/Runner.elm` replaces the `elm-test` program, which does
not optimise and needs a local socket that the sandbox forbids; the tests are ordinary `elm-explorations/test` ones.

**Limits.** The `Makefile` gives Node 4000 KB of stack and 2 GB of heap, and `bench` prints both. A crash or a stack
overflow in Elm is caught and reported; a full heap ends the process, so each suite and each benchmark has a process of
its own.

**What `bench` measures.** V8 compiles hot code while it runs, so a call repeats in rounds of half a second until five
in a row agree within 3 % (20 s at most, else the line says `NOT STEADY`). Then comes the measurement of the other
ports: the median of 21 samples of at least 10 ms, 5 samples for calls over 100 ms. The loop over the calls is in Elm,
and only the call into Elm is timed, as its reply may wait for a timer. The line also gives the very first call, the
length of the warm-up, and the processor time per elapsed time, which exceeds 1 where the garbage collector's threads
work.

Benchmark one thing after another on a quiet machine and record the load average.

## Layout and conventions

- `src/DayNN.elm` exposes `partOne` and `partTwo`, records of type `Puzzle.Part`: the example file and up to three
  versions, each `String -> Result Error String`. `src/Days.elm` lists the days, `tests/AllTests.elm` their tests.
- The versions of a part:
  - **naive** (`naiveOne`, `naiveTwo`): the first straightforward solution, the oracle for tests. It may refuse an input
    that would take it too long as `Unsupported`.
  - **reference** (`solveOne`, `solveTwo`): the algorithm every port shares, `../docs/algorithms.md`.
  - **best** (in `src/DayNN/Best.elm`, whole solvers or only the search): only where the reference takes over 10 ms and
    best is at least twice as fast. Otherwise best = reference.
  - Where the parts differ only by an argument, one `naive` and one `solve` take it, as on day 1.
- Order of a file: `partOne`, `partTwo`, constants, naive, reference, helpers, parser.
- Readability comes before speed; parts under 10 ms are not tuned.
- Names shared by all days: a limit is a constant `maxStates`, `maxGuesses`, … with a comment on the time and memory it
  bounds; the open nodes of a search are its `queue`, whatever the data structure; the parser is `parse`.
- A limit that a test must reach is a parameter of an exposed function (`solveTwoWithin maxStates`), so that the test
  can lower it.
- Solutions use `elm/core` and `elmcraft/core-extra`, no other package: no `Debug`, no ports, no JavaScript.
- **Look into core-extra before writing a helper.** `Result.Extra.combineMap` and `foldlWhileOk` are the loops that stop at
  the first error, `Result.Extra.filter` is the check that refuses a value. What to know: `List.Extra.unique` is
  quadratic, `Dict.Extra.any`, `all` and `find` go through everything, and `String.Extra` knows more blanks than a puzzle
  means, so text is still read with `Text`.
- Shared modules: `Grid` (positions, directions, maps of text), `Search` (breadth-first), `Heap` (a priority queue),
  `Fraction`, `Checked` and `Text`. `Grid.Direction` is no key for a `Dict`, as Elm compares no custom types; day 12
  therefore has directions of its own.
- **Errors are values** (`Puzzle.Error`): `NoAnswer`, `Malformed`, `Unsupported`. A solution never crashes on an input:
  no `modBy 0`, and no recursion other than a tail call where the depth depends on the input.
- **A tail call is a loop only when it is direct.** `f (n - 1) (x :: list)` is one; `list |> f (n - 1)` and
  `f (n - 1) <| list` are not and overflow the stack.
- **Integers are exact up to 2⁵³ − 1**, where the other ports have 64 bits or no limit. Beyond that `+`, `-` and `*`
  round silently: use `Checked` wherever values from the input could get that far, which makes the result
  `Unsupported`. A larger number in the text is `Malformed`.
- `//`, `truncate` and `Bitwise` keep only 32 bits: for larger values use `Checked.floorDiv`. `modBy`, `remainderBy`,
  `floor` and `round` are exact.
- Read words with `Text.words` and `Text.linesOfWords`, maps with `Text.rowsOfMap` or, where blanks around a row are
  allowed, `Text.words`, other text by `Text.lines`, numbers with `Text.toNumber`. Not with
  `String.words`, `String.lines` or `String.toInt`, which know more blanks and round.
- `Dict` and `Set` are balanced trees with ordered keys and stand in for the hash maps of the other ports. Keys are
  numbers, characters, strings, and tuples and lists of them; keys packed into an `Int` belong into a best version.
  The one exception is the state of day 10, as in every port (`../docs/algorithms.md`).
- No costly constants at the top level: they are computed when the program starts, also when nobody uses them, and
  escape the measurement.
- `tests/DayNNTest.elm`: the examples, edge cases and random inputs on which the versions must agree, with the checks of
  `tests/Check.elm`. `make test` adds the accepted answers on the real input by itself.
- `docs/dayNN.md`: the task in our own words, the solution, what Elm brought, measurements, rejected attempts, tests.
