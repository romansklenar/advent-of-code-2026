# Advent of Code 2026 – Swift

The same puzzles as the other ports next door, solved again from scratch in Swift (standard library
only, no Foundation). The shared `../data/` holds the inputs, examples and `answers.txt`; nothing is
copied here. Lessons learnt: [`docs/lessons.md`](docs/lessons.md); public Swift
solutions compared with ours: [`docs/community.md`](docs/community.md).

## Setup

Swift 6.4 (Xcode, or on macOS just the Command Line Tools). No dependencies. In Claude Code's Bash
sandbox SwiftPM cannot build; run it outside.

## Commands

Run from `swift/`.

| Command | What it does |
|---|---|
| `make check` | before a commit: lint, every test, and the check that all versions agree |
| `make test FILTER=Day01` | one day's tests (without `FILTER`: all, with the accepted answers) |
| `make solve DAYS="1 7"` | answers on the real input with times, checked against `data/answers.txt` |
| `make bench DAYS=1` | warm time of one call of every version (median of 21 samples of ≥ 10 ms, 5 for calls over 100 ms) |
| `make bench-check` | no timing: every version gives the same answer (it says where the naive one refuses the input) |
| `make format` | `swift format` in place |

Tests run optimised: the naive versions are far too slow in a debug build. Overflow and bounds checks
stay on in a release build, so nothing is hidden. The `Makefile` passes the path of the Swift Testing
macros, which SwiftPM does not find with the Command Line Tools alone.

Benchmark one thing after another on a quiet machine and record the load average (`uptime`).

## Layout and conventions

- `Sources/AdventOfCode/DayNN/DayNN.swift`: `enum DayNN` as a namespace with `static let day`, which
  lists the parts and their versions, and one `static func` per version, `(String) throws -> Answer`
  (`Int`, or `String` when the answer is not a number).
- Up to three versions of a part:
  - **naive** (`partOneNaive`): the first straightforward solution, the oracle for tests. It may
    refuse an input that would take it too long with `AoCError.unsupported`.
  - **reference** (`partOne`): the algorithm every port shares, `../docs/algorithms.md`.
  - **best** (`partOneBest`, in `DayNN/DayNNBest.swift`): only where it is at least 1.5× faster than the
    reference on a part that takes over about a millisecond. Otherwise best = reference.
- Readability comes before speed; parts well under a millisecond are not tuned.
- Errors: `AoCError.noAnswer`, `.malformed` (also a number in the text that does not fit an `Int`) or
  `.unsupported` (also a computed value beyond `Int`). A solution never traps on an input and
  never returns a silently wrong value: where values from the input can overflow, it uses the checked
  `adding`, `subtracting` and `multiplied(by:)`.
- Numbers in the text are read with `Int(_:)`, which also accepts a sign (`+7`), except on day 5.
- `Support/`: `Day`, `Part`, `Version`, the errors, the data files and splitting text into words.
  `AllDays.swift`: the registry.
- `Tests/AdventOfCodeTests/DayNNTests.swift`: the examples, edge cases, and random inputs on which the
  versions must agree. `AnswersTests.swift` checks every version on the real inputs, except
  naive ones that refuse them (day 9 part two, days 10 and 12).
- `docs/dayNN.md`: the task in our own words, the solution, measurements, rejected attempts.
