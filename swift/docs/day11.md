# Day 11: Sprawling Warehouse (Swift)

Solution: [`Day11.swift`](../Sources/AdventOfCode/Day11/Day11.swift) · tests:
[`Day11Tests.swift`](../Tests/AdventOfCodeTests/Day11Tests.swift) · other languages:
[Rust](../../rust/docs/day11.md), [Go](../../go/docs/day11.md),
[Kotlin](../../kotlin/docs/day11.md), [Python](../../python/docs/day11.md),
[Elixir](../../elixir/docs/day11.md), [Elm](../../elm/docs/day11.md),
[Ruby](../../ruby/docs/day11.md), [Rattle](../../rattle/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a machine with one register. Each line adds a constant to it
(`acc = acc + X`) or subtracts it from a constant (`acc = X - acc`), and may carry a strict condition
(`if acc < Y`, `if acc > Y`); when it is false, the line is skipped. Part one: the result when the
register starts at 2026. Part two: how many integers, negative ones included, end at 2026.

- An empty program is the identity: 2026 and one start.
- No start at all is a valid answer, 0, so this day has no `noAnswer`.
- A line outside the grammar, or a number that does not fit an `Int`: `malformed`. Words may be
  separated by any spaces or tabs; blank lines are skipped.
- A computed value beyond `Int`: `unsupported`. In part two that includes the range of starts, so
  some programs with huge constants are refused although their answer would be easy.

## Solution

**Part one** runs the program. It is already the plain simulation, so there is only the reference and
no naive twin.

**Part two.**

- **Naive:** go backwards. Start with the set {2026} and, from the last line to the first, replace it by
  the values from which that line leads into it: the values the line leaves alone, and the shifted or
  mirrored ones where it runs. The sets are the standard library's `RangeSet`; the answer is the size of
  the last one. It shares only the parser and the overflow limit with the reference and also solves the
  real input. The idea is from a community solution ([`community.md`](community.md)).
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A line changes the
  distance from 0 by at most |X|, so only starts within `reach` = 2026 + Σ|X| of 0 can end at 2026. Follow *how
  many* starts reach each value of the register, not which ones. That count is a step function,
  kept as an unsorted list of changes ("from `value` upwards, `by` more starts"). At first every
  start in the range counts once. For each line:
  - a condition splits the list at its limit. The part below gets a change back to 0 at the limit
    and the part above one from 0, so that each is a complete step function again;
  - on the side where the line runs, an addition shifts the changes. A mirror also reverses their
    direction: a step up at `value` becomes a step down just above the image of `value`.

  The answer is the sum of the changes at or below 2026. A condition adds at most two changes, so
  this is O(n²) for n lines, however scattered the starts are.
- **Best = reference:** both parts take well under a millisecond.

## What Swift brought

- **An enum with a payload** (`Condition`) and an optional for "no condition" leave no invalid
  instruction to represent; `switch` checks that every case is handled.
- **`for … in program where …`** puts the condition where the puzzle has it: a line that does not
  apply is skipped.
- **`RangeSet`** (standard library since Swift 6) has union, intersection and subtraction, so the
  backward version is a few lines of set algebra.
- **A throwing method passes as a value** (`moving.map(instruction.move)`).
- **`abs(Int.min)` traps.** `magnitude` returns a `UInt`, and `Int(exactly:)` then says whether it
  fits. `Y + 1` for a `>` condition would trap at `Int.max` as well; there the limit stays `Int.max`.
  The Go and Rust ports avoid both by refusing the values at each end of the range as malformed.
- **No pattern matching on arrays or words**, so the parser compares the words by index, which is
  the least readable part of the file.

## Measurements

One call, parsing included, `bench 11`. Swift 6.4, Apple M4 Pro, load average about 7 (other work
running), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive, real input | none | 88 ms |
| **reference, real input** | **81–82 µs** | **184–194 µs** |
| reference, example | 5.7 µs | 8.4 µs |

The real-input rows are three runs, the example rows one. In a short profile (1 s, real input, both
parts together) splitting the lines into words was the largest single item, followed by reference
counting and allocation. That fits part one, where the program itself is only one addition or
subtraction per line.

## Rejected attempts

- **Keeping the changes sorted** by value, with a sort after every line. This was the first version:
  193 µs in a single run, so no measurable difference, but it needs a merge step the unsorted list
  does without.
- **Running the program from every start within `reach`:** the first naive version. It had to refuse the
  real input, so it now serves only as a second oracle in the tests.
- **Going backwards as the reference:** the set breaks into very many ranges, some 400 times slower.

Not tried: a parser on bytes without the arrays of words. It would probably save most of part one,
but at this size it is not worth the code.

## Tests

`make test FILTER=Day11Tests`: the example; the empty
program; single lines with zero, one and two starts; strict conditions just at the limit; blank
lines, `\r\n` and spacing; malformed lines; overflow in both parts; conditions at `Int.min` and
`Int.max`; and 500 seeded random programs with constants chosen so that the values stay near the
limits, where both versions must also agree with running every start. The answers 0 to 4 all occur.

Checked by breaking the code: a mirror without its `+ 1`, a `>` condition split at `Y` instead of
`Y + 1`, and a `<` that accepts equality each make the example, the random programs and at least one
edge-case test fail.
