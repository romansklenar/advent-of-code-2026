# Day 2: Fulminating Farmland (Elixir)

Solution: [`day02.ex`](../lib/aoc/day02.ex) · tests: [`day02_test.exs`](../test/aoc/day02_test.exs) · other languages:
[Rust](../../rust/docs/day02.md), [Go](../../go/docs/day02.md), [Swift](../../swift/docs/day02.md),
[Kotlin](../../kotlin/docs/day02.md), [Python](../../python/docs/day02.md), [Elm](../../elm/docs/day02.md),
[Ruby](../../ruby/docs/day02.md), [Rattle](../../rattle/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Waypoints along a line repeat six colours, `r o y g b v`, and a robot starts on a red one. The input is a program of
colour letters. Each sends the robot forward to the next waypoint of that colour: 1 to 5 waypoints, or a full lap of 6
for the colour it stands on. Part one: the total distance. Part two: the same letters in another order, in which the
robot always takes the remaining instruction that moves it furthest; the total distance again.

The contract is the one every port shares:

- space, tab, `\n`, `\r` and form feed are skipped anywhere, so the final newline is no instruction;
- an empty program travels 0 in both parts;
- any other byte is `:malformed`, also a capital letter, a vertical tab, NUL or a no-break space.

`Aoc.Text.words/1` separates at every byte up to the space, so it would accept a vertical tab and NUL. The day
therefore has its own constant of five bytes.

## Solution

Waypoints and colours are numbers. The robot starts at waypoint 0, and waypoint `p` has the colour `rem(p, 6)`: red is
0, violet 5. Since the robot only moves forward from 0, its last waypoint is also the distance.

**Part one**

- **Naive:** walks from waypoint to waypoint until the colour matches.
- **Reference:** adds up `(to − from − 1) mod 6 + 1` over neighbouring instructions, red being put before the first.
  O(n).

**Part two**

- **Naive:** the rule taken literally. Before every move it walks to the next waypoint of each remaining instruction,
  goes to the furthest and removes one instruction of that colour. Different colours never share a waypoint, so there
  are no ties that matter. O(n²), so it refuses more than 10 000 instructions as `:unsupported`, like Swift and Kotlin.
- **Reference:** the closed form of [`algorithms.md`](../../docs/algorithms.md). Nothing is further than a lap, so the
  robot uses up red first. The next furthest colour is always the nearest one behind, so it goes on through v, b, g, y
  and o, using up each one present, and never passes red again. Every move is a lap less the colours it steps back.
  Those steps add up to the way from red back to the lowest colour `c` other than red (o = 1 … v = 5):

  > **6n − (6 − c)** for n instructions, or **6n** when there is nothing but red.

  Example: `rybryb` has n = 6 and c = 2 (yellow), 36 − 4 = 32. O(n).

  The formula needs only two facts from the colour counts: their sum, which is the length of the program, and the lowest
  colour present. The code takes both from the list and builds no map of counts.

**Best = reference** in both parts: they take microseconds.

The versions share the parser, which only the tests with fixed answers and errors check. They share nothing else: the
naive ones walk, the references calculate.

## What Elixir and the BEAM brought

- **`Enum.min/2` takes a fallback for an empty list.** With 6, the red at the end of the lap, a program of nothing but
  red and an empty one need no case of their own.
- **`Enum.zip_with/3` stops at the shorter list**, so `[red | program]` zipped with `program` gives exactly the pairs
  of neighbours, also for an empty program.
- **`Integer.mod/2`, not `rem/2`:** `rem` has the sign of the dividend, so it is wrong on every step back and for the
  same colour.
- **A comprehension over `<<byte <- input>>` reads bytes**, so invalid UTF-8 is simply malformed.
  `String.to_charlist/1` would raise on it.

## Measurements

One warm call on the real input, parsing included, each version in a virtual machine of its own, two rounds in turns.
Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average 7.5 to 8.8 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 30–34 µs | 10.3–11.3 ms | 1.8–4.0 ms, 12.6–13.2 ms |
| **reference** | **39–43 µs** | **37–38 µs** | 2.6–6.9 ms, 1.9–2.0 ms |

The naive part one is a little faster than the reference. The likely reason is that it goes through the list once and
builds no second one; this was not profiled.

## Rejected attempts

Two rounds in turns with the reference (part one 39 µs, part two 36–37 µs), load average 6.2 to 7.5:

| Variant | Part | Time |
|---|---|---|
| one recursion over the binary, no lists | one | 8.3–9.7 µs (one of the two runs not steady) |
| one recursion over the binary, no lists | two | 4.0–4.7 µs |
| `Enum.frequencies/1`, then the sum and the lowest key of the map | two | 69 µs |

- **One recursion** skips whitespace, looks up the colour and keeps the running total (part one) or the count and the
  lowest colour (part two). It is 4 to 9 times faster, but saves only about 30 µs and mixes parsing with solving. That
  is far below the millisecond from which a best variant is worth its code.
- **A map of counts** is slower and longer, and the formula does not need the single counts.

## Tests

`make test FILTER=day02`: the examples; each single instruction; only red; empty and blank input; whitespace around and
inside the program; malformed bytes and invalid UTF-8; the limit of the naive part two, at it and one above; a program
of 200 000 instructions, which the naive part two refuses; both versions on every program of up to five instructions
and on 500 seeded random programs over random subsets of the colours; the accepted answers.

Checked by breaking the code. The examples, the whitespace test, the short and the random programs and the accepted
answers fail each time, except in the last case:

- part two shortened by `c` instead of `6 − c`: also the single instructions, only red, the empty and the long program;
- the highest colour instead of the lowest: also the long program;
- `rem` for `mod` in part one: also the single instructions and only red;
- a vertical tab taken as whitespace: only the test of malformed bytes.
