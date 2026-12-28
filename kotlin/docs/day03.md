# Day 3: Foggy Forest (Kotlin)

Solution: [`Day03.kt`](../src/commonMain/kotlin/aoc/day03/Day03.kt) · tests:
[`Day03Test.kt`](../src/commonTest/kotlin/aoc/day03/Day03Test.kt) · other languages:
[Rust](../../rust/docs/day03.md), [Go](../../go/docs/day03.md), [Swift](../../swift/docs/day03.md),
[Python](../../python/docs/day03.md), [Elixir](../../elixir/docs/day03.md),
[Elm](../../elm/docs/day03.md), [Ruby](../../ruby/docs/day03.md),
[Rattle](../../rattle/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a map of trees (`#`) and ground (`.`). Count the squares, of any size, with a tree in each of their four
corners. Part one: only squares parallel to the map. Part two: squares at any rotation, their corners still on cells.

The rows are the words of the input, so blank lines, `\r\n` and spaces around a row are ignored. A map without trees
has 0 squares. Errors:

- no rows at all: no answer;
- rows of different lengths (a missing cell is not taken for ground), or a cell other than `#` and `.`: malformed.

Unsupported never happens: the input holds no numbers, and the count stays below the square of the number of trees,
far from the limit of a `Long`.

## Solution

In each version both parts are one function; part one only narrows its search.

- **Naive:** takes every two trees as opposite corners. They fix the square, and its other two corners are cells only
  if the steps down and right between the trees have an even sum. Looks these up in a `HashSet` of positions. Every
  square has two diagonals, so the count is halved. Part one keeps the diagonals that go as far down as sideways.
  O(t²) for t trees in both parts. It counts by another rule than the reference, but shares the parser, which the
  tests check against fixed results. It replaced the very first solution, every tree with every side that goes right
  and not up, because that one counted by the reference's rule.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Walking round a square, each side
  is the previous one turned by 90°, so exactly one of the four goes right and not up. Pair each tree with the trees at
  the other end of such a side, from the sorted tree columns of each row, and look up the other two corners in the map.
  Each square is found once. Part one allows only sides that go 0 down. The bounds on `down` and `right` keep both
  corners on the map. At worst O(t²).
- **Best = reference:** part two takes under a millisecond, the limit from which a best variant is considered. Bit
  masks would be about 3× faster (below).

## What Kotlin and the JVM brought

- **The rows stay strings.** `rows[row][column]` is the lookup, with no grid to build or index to compute. It is as
  readable as a grid, and a wrong column throws instead of reading the neighbouring row.
- **`0..minOf(a, b, c)`** states the three bounds of the search in one place, and an empty range just does nothing.
- **A lambda chooses the diagonals** in the naive version, a number (`maxDown`) the sides in the reference.
- **Shifts use only the low six bits of the distance**, so `x shl 64` is `x`, not 0. The rejected masks need
  `(x shl 1) shl (63 - n)` to join two words.
- **The first call takes about ten times the warm one in part two and fifty times in part one.** The likely reason is
  that the JVM starts by interpreting; this was not profiled.

## Measurements

One warm call on the real input, parsing included, `bench 3`, versions in turns, two rounds. Kotlin 2.5.0, JDK 25,
Apple M4 Pro, load average 4.8 to 5.3 (other work running), so **provisional**:

| Version | Part one | Part two | First call (part one, two) |
|---|---|---|---|
| naive | 2.6–2.7 ms | 11.0–11.4 ms | 21 ms, 28 ms |
| **reference** | **82 µs** | **876–899 µs** | 4 ms, 8–9 ms |

Variants of the reference, in turns with it, three rounds, load average 3.9 to 5.1:

| Variant | Part one | Part two |
|---|---|---|
| **the reference itself** | **83–91 µs** | **842–850 µs** |
| a flat `BooleanArray` for the cells | 111–116 µs | 783–811 µs |
| start at the first tree to the right | 89–91 µs | 649–707 µs |
| bit masks by row, column and diagonal | not tried | 277–278 µs |

## Rejected attempts

- **Bit masks by row, column and diagonal**, the idea of Rust's best variant: for a tree and a number of rows down,
  the other three corners lie on one row, one column and one diagonal, so `countOneBits()` of three masks checks 64
  sides at once. 3.0× faster in part two; its answer was checked on the real input only. It needs three views of the
  map and windows that cross words, some forty lines, and the reference is already below a millisecond. If part two
  ever had to be faster, this is the way.
- **Starting at the first tree to the right** through a count of trees up to each cell, as in Go, instead of skipping
  the trees before it: 1.2 to 1.3× faster in part two, a little slower in part one. Below 1.5×, and one more table.
- **A flat `BooleanArray`**, as in most other ports: about 1.05× faster in part two, 1.3× slower in part one, probably
  because the array has to be filled first (not profiled).

## Tests

`make test FILTER=Day03Test`: the example; tilted squares in both mirror images; a rectangle, a parallelogram, a rhombus
and a square without one corner; squares whose last corner would lie off each edge of the map; full maps of several
shapes against a formula; maps without trees or squares; empty input; blank lines, `\r\n` and spaces; ragged maps, one
of them with a huge bounding box, and unknown cells; 1 000 seeded random maps of up to 12 × 12 cells on which both
versions agree; the accepted answers.

Checked by breaking the reference:

- a side one cell too short at the lower edge, no bound at the left edge, or a tree paired with itself: the example,
  the full maps, the random maps and others fail;
- a side turned wrongly, so that tilted squares become parallelograms: the example still passes; the tilted squares,
  the random maps and the accepted answers fail;
- no check of the row lengths: only the test of malformed maps fails.
