# Advent of Code 2026 – Kotlin

The same puzzles as the other ports next door, solved again from scratch in Kotlin with nothing but the common
standard library. The shared `../data/` holds the inputs, examples and `answers.txt`; nothing is copied here.

## Setup

```sh
scripts/toolchain.sh    # JDK 25, Gradle and ktlint (mise.toml) into .toolchain/; needs mise
```

Everything stays in `kotlin/.toolchain/` (gitignored, about 0.8 GB), the libraries that Gradle downloads too: delete
that directory to uninstall it all. Without it the `Makefile` uses the tools on `PATH`.

In Claude Code's Bash sandbox Gradle cannot run (it needs a local port), so run `make` outside it. `ktlint` and the
built program run inside.

## Commands

Run from `kotlin/`.

| Command | What it does |
|---|---|
| `make check` | before a commit: lint, every test, and the check that all versions agree |
| `make test FILTER=Day01Test` | one day's tests with its accepted answers (without `FILTER`: all); prints failures only |
| `make solve DAYS="1 7"` | answers on the real input with the time of this first call, checked against `data/answers.txt` |
| `make bench DAYS=1` | warm time of one call of every version, each in a process of its own |
| `make bench-check` | no timing: every version gives the same answer (it says where the naive one refuses the input) |
| `make format` | `ktlint --format` in place |
| `make stop` | ends the Gradle daemon |

Without `make`: `java -cp "build/dist/*" aoc.MainKt` lists the commands of the program, among them `solve --startup`, which
measures the start alone. `scripts/bench.sh --no-naive` leaves the naive versions out. `make native`
builds the same sources with Kotlin/Native for x86-64 Linux; its compiler is a large download, so we do it on the
benchmark VM only.

**What `bench` measures.** The JVM interprets first and compiles hot code in steps, so a call repeats in rounds of
half a second until five in a row agree within 3 % (20 s at most, else the line says `NOT STEADY`). Then comes the
measurement of the other ports: the median of 21 samples of at least 10 ms, 5 samples for calls over 100 ms. The line
also gives the very first call, the length of the warm-up and the processor time per elapsed time, which shows
work of the garbage collector and the compiler on other cores.

Benchmark one thing after another on a quiet machine and record the load average (`uptime`).

## Layout and conventions

- `src/commonMain/kotlin/aoc/dayNN/DayNN.kt`, package `aoc.dayNN`: `val dayNN = Day(...)` lists the parts and their
  versions; one function per version, `(String) -> Long` (or `Int`, or `String` when the answer is not a number). A limit
  that tests lower is a second parameter with a default.
  Everything else in the file is `private`, or `internal` where the best version or a test needs it.
- Up to three versions of a part:
  - **naive** (`partOneNaive`): the first straightforward solution, the oracle for tests. It may refuse an input
    that would take it too long as unsupported.
  - **reference** (`partOne`): the algorithm every port shares, `../docs/algorithms.md`.
  - **best** (`partOneBest`, in `DayNNBest.kt`): only where it is at least 1.5× faster than the reference on a part
    that takes over about a millisecond. Otherwise best = reference.
- Order of a file: `val dayNN`, constants, naive, reference, helpers, parser.
- Readability comes before speed; parts well under a millisecond are not tuned.
- Errors: `noAnswer(…)`, `malformed(…)` (also a number in the text that does not fit a `Long`) or `unsupported(…)`
  (also a computed value beyond `Long`). A solution throws nothing else and never returns a silently wrong value.
- **Kotlin's integers wrap around silently.** Compute in `Long`, and where values from the input can overflow use
  `plusExact`, `minusExact` and `timesExact` (`CheckedMath.kt`).
- **Only the common standard library:** no `java.*`, no `Math`, nor what only the JVM has (`toSortedMap`,
  `String.format`). `make build` and `make test` check it. The same sources can then compile with Kotlin/Native.
- Read words with `words` and `linesOfWords` and numbers with `toNumber()`, which also accepts a sign (`+7`); maps line by
  line with `split('\n')`, not `lineSequence()`, which also ends a line at a lone `\r` (`Text.kt`). No regular
  expressions.
- No recursion whose depth grows with the input: the stack of a JVM thread is small.
- `Platform.kt` and its two implementations are the only code that depends on the platform.
- `src/commonTest/kotlin/aoc/dayNN/DayNNTest.kt`: the examples, edge cases, random inputs on which the versions must
  agree, and the accepted answers on the real input, except for naive versions that refuse it.
- `docs/dayNN.md`: the task in our own words, the solution, measurements, rejected attempts.
