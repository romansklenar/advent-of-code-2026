# Day 2: Fulminating Farmland (Swift)

Solution: [`Day02.swift`](../Sources/AdventOfCode/Day02/Day02.swift) · tests:
[`Day02Tests.swift`](../Tests/AdventOfCodeTests/Day02Tests.swift) · other languages:
[Rust](../../rust/docs/day02.md), [Go](../../go/docs/day02.md),
[Kotlin](../../kotlin/docs/day02.md), [Python](../../python/docs/day02.md),
[Elixir](../../elixir/docs/day02.md), [Elm](../../elm/docs/day02.md),
[Ruby](../../ruby/docs/day02.md), [Rattle](../../rattle/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Waypoints along a line repeat in six colours, `r o y g b v`, and a robot starts on a red one. The
input is a program of colour letters; each sends the robot forward to the next waypoint of that
colour, 1 to 6 waypoints away (6 for the colour it stands on). Part one: the total distance. Part
two: the same, after reordering the program so that the robot always takes the remaining
instruction that moves it furthest.

The contract is the one every port shares:

- space, tab, `\n`, `\r` and form feed are skipped anywhere, so the final newline is no instruction;
- an empty program travels 0 in both parts (an empty sum);
- any other byte is `malformed`, also a capital letter, a vertical tab or a no-break space.

## Solution

A colour is its index in `roygbv`, red being 0.

### Part one

- **Naive:** step from waypoint to waypoint until the colour matches.
- **Reference:** add up `(to − from + 5) mod 6 + 1` over consecutive instructions. O(n).

### Part two

- **Naive:** follow the rule literally: before each move compare all the remaining instructions, take
  the furthest and remove it. There are no ties between colours, as each lies at a different
  distance. O(n²), so it refuses more than 10 000 instructions with `unsupported`, before the
  search starts.
- **Reference:** a closed form over the colour counts. The furthest waypoint has the robot's own
  colour (6), the next furthest the colour just behind (5), and so on. So the robot uses up red, then
  steps back through violet, blue, green, yellow and orange, using up each one present, and never
  passes red again. Every move is a lap of 6, less the steps back. Those add up to the
  way from red back to the lowest colour `c` other than red (orange 1 … violet 5), which is
  `6 − c`. For `n` instructions the distance is `6n − (6 − c)`, or `6n` with nothing but red.
  Example: `rybryb` has n = 6 and c = 2 (yellow), 36 − 4 = 32. O(n).

**Best = reference** in both parts: they take microseconds.

The naive and reference versions share the parser, and the naive part two uses the same `distance`
as the reference of part one (which the waypoint walk checks). The parser is checked against fixed answers.

## What Swift brought

- **`"roygbv".utf8` as an array is the whole colour table:** `firstIndex(of:)` turns a byte into a
  colour and returns nil for anything else, so validation needs no second table.
- **Bytes settle the `\r\n` and accent questions.** As a `Character`, `\r\n` is one element and
  `r` with a combining accent is not `r`. As bytes, `\r` and `\n` are skipped one by one and
  the accent is malformed.
- **`while let next = remaining.indices.max(by:)`** ends the naive loop by itself, since `max` of an
  empty collection is nil.
- **Overflow cannot happen here:** the distance is at most 6 per byte of input. The reference still
  uses the checked `adding` and `multiplied(by:)`, as the convention asks, but no test can reach
  that error.

## Measurements

One call on the real input, parsing included, `bench 2`, three runs. Swift 6.4, Apple M4 Pro, load
average about 13 (other agents building), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive | 6.0 µs | 1.53–1.57 ms |
| **reference** | **4.6–4.7 µs** | **5.0 µs** |

## Rejected attempts

None were written. Not tried, as microseconds are not worth more code: a 256-entry table from byte to
colour, and solving without the intermediate array, as the Go port does.

## Tests

`make test FILTER=Day02Tests`: the examples from `data/examples` and the shorter ones of the
statement; each single instruction; only red; empty and blank input; whitespace around and inside the
program; malformed bytes; the limit of the naive part two, just at it and one above; both versions
on every program of up to five instructions and on 500 seeded random programs over random subsets of
the colours, all far below the naive limit.

Checked by breaking the code: with a robot that never leaves red, with the shortening of part two
taken as `c` instead of `6 − c`, and with the highest colour in place of the lowest, the examples and
both agreement tests fail.
