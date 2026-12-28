# Day 2: Fulminating Farmland (Kotlin)

Solution: [`Day02.kt`](../src/commonMain/kotlin/aoc/day02/Day02.kt) · tests:
[`Day02Test.kt`](../src/commonTest/kotlin/aoc/day02/Day02Test.kt) · other languages:
[Rust](../../rust/docs/day02.md), [Go](../../go/docs/day02.md), [Swift](../../swift/docs/day02.md),
[Python](../../python/docs/day02.md), [Elixir](../../elixir/docs/day02.md),
[Elm](../../elm/docs/day02.md), [Ruby](../../ruby/docs/day02.md),
[Rattle](../../rattle/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Waypoints along a line repeat six colours, `r o y g b v`, and a robot starts on a red one. The input is a program of
colour letters. Each sends the robot forward to the next waypoint of that colour: 1 to 5 waypoints, or a full lap of 6
for the colour it stands on. Part one: the total distance. Part two: the same letters in another order, in which the
robot always takes the remaining instruction that moves it furthest; the total distance again.

The contract is the one every port shares:

- space, tab, `\n`, `\r` and form feed are skipped anywhere, so the final newline is no instruction;
- an empty program travels 0 in both parts;
- any other character is malformed, also a capital letter, a vertical tab or a no-break space.

## Solution

A colour is its index in `"roygbv"`, so red is 0.

**Part one**

- **Naive:** goes from one waypoint to the next until the colour matches. The answer is the position at the end.
- **Reference:** adds up `(to − from − 1) mod 6 + 1` over neighbouring instructions, red being put before the first.
  O(n).

**Part two**

- **Naive:** the rule taken literally. Before every move it walks to the next waypoint of each remaining instruction,
  takes the furthest and removes it. The six colours lie at six different distances, so there are no ties. O(n²), so
  it refuses more than 10 000 instructions as unsupported before it starts.
- **Reference:** a closed form. Nothing is further than a lap, so the robot uses up red first. The next furthest colour
  is always the one just behind, so it goes on through v, b, g, y and o, using up each one present, and never passes
  red again. Every move is a lap less the colours it steps back. Those steps add up to the way from red back to the last
  colour used, the lowest one `c` other than red (o = 1 … v = 5):

  > **6n − (6 − c)** for n instructions, or **6n** when there is nothing but red.

  Example: `rybryb` has n = 6 and c = 2 (yellow), 36 − 4 = 32. O(n).

**Best = reference** in both parts: they take about ten microseconds.

The versions share the parser, which only the tests with fixed answers and errors check. They share nothing else: the
naive ones walk, the references calculate.

## What Kotlin and the JVM brought

- **`zipWithNext(::distance).sum()` is the whole of part one.** It is a little slower than the
  naive walk (below), probably because it builds two more lists (not profiled).
- **`%` has the sign of the dividend**, so `(to - from - 1) % 6` is negative on every step back and for the same colour.
  `mod` is right; with `%` seven of the ten tests fail.
- **`distance` returns a `Long`** through its `+ 1L`, so `sum()` adds `Long`s. A string can hold almost 2³¹ letters, so
  an `Int` total could wrap around; a `Long` cannot (6 per letter), and no checked arithmetic is needed.
- **`isWhitespace()` accepts too much**, such as a no-break space and a vertical tab. The shared `words` accepts every
  character up to the space. The contract wants just five characters, so the day has its own short constant.
- **On a `MutableList<Int>`, `remove(x)` removes the element x** and `removeAt(i)` the one at an index. In Java
  `remove(int)` means the index.

## Measurements

One warm call on the real input, parsing included, each version in a process of its own, in turns. Kotlin 2.5.0,
JDK 25, Apple M4 Pro, load average 5.8 to 7.1 (other agents working), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 8.9 µs | 1.40–1.42 ms | 0.8 ms, 11 ms |
| **reference** | **11.1–11.2 µs** | **9.1–9.5 µs** | 0.9–1.1 ms |

Variants, three rounds in turns with the reference:

| Variant | Part | Time | Against the reference |
|---|---|---|---|
| one loop over the text, no lists | one | 3.9 µs | 2.9× faster |
| `asSequence()` in place of lists | one | 13.7–14.0 µs | 1.2× slower |
| one loop over the text, no lists | two | 3.6–3.7 µs | 2.5× faster |

## Rejected attempts

- **One loop over the text** that skips whitespace, looks up the colour and keeps the running total (part one) or the
  count and the lowest colour (part two). Clearly faster, but it saves 5 to 7 µs and mixes parsing with solving. A
  likely reason is that it creates no lists and boxes no `Int`s; this was not profiled.
- **Sequences** read the same as the lists and avoid the lists in between, but were slower, and the first call takes
  7 to 8 ms instead of 1 ms.

Not tried: a table from character to colour, as in the Go and Rust ports.

## Tests

`make test FILTER=Day02Test`: the examples; each single instruction; only red; empty and blank input; whitespace around
and inside the program; malformed characters; the limit of the naive part two, at it and one above; both versions
on every program of up to five instructions and on 500 seeded random programs over random subsets of the colours; the
accepted answers.

Checked by breaking the code. The examples, the whitespace test, the short and the random programs and the accepted
answers fail each time, except in the last case:

- part two shortened by `c` instead of `6 − c`: also the single instructions and the naive limit;
- the highest colour instead of the lowest: nothing more;
- a distance of 0 for the same colour, or `%` for `mod`: also the single instructions and only red;
- `isWhitespace()` for the five characters: only the test of malformed text.
