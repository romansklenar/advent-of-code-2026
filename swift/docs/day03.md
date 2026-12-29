# Day 3: Foggy Forest (Swift)

Solution: [`Day03.swift`](../Sources/AdventOfCode/Day03/Day03.swift) · tests:
[`Day03Tests.swift`](../Tests/AdventOfCodeTests/Day03Tests.swift) · other languages:
[Rust](../../rust/docs/day03.md), [Go](../../go/docs/day03.md),
[Kotlin](../../kotlin/docs/day03.md), [Python](../../python/docs/day03.md),
[Elixir](../../elixir/docs/day03.md), [Elm](../../elm/docs/day03.md),
[Ruby](../../ruby/docs/day03.md), [Rattle](../../rattle/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a rectangular map of trees (`#`) and ground (`.`). Count the squares, of any size, that
have a tree in each of their four corners. Part one: only squares parallel to the map. Part two:
squares at any rotation, their corners still on grid cells.

The rows are the words of the input, so blank lines, `\r\n` and spaces around a row are ignored.
A map without trees has 0 squares. Errors:

- no rows at all: `noAnswer`;
- rows of different lengths, or a cell other than `#` and `.`: `malformed`.

`unsupported` never happens: the input holds no numbers, and the count of squares is below the square
of the number of trees, far from the limit of an `Int`.

## Solution

In each version both parts are one function; part one only narrows its search. `Forest` parses the
map into a row-major `[Bool]` and the sorted tree columns of each row.

- **Naive:** every square has one corner on each side of its upright bounding box, all at the same
  offset along the side. Try every box that fits on the map and every offset (part one: only 0) and
  look at the four corners. For an n × n map O(n³) and O(n⁴). It uses the cells but not the tree
  columns, counts by a different rule than the reference, and never abstains. The parser is shared,
  so the tests check that against fixed answers.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Walking round a
  square, each side is the previous one turned by 90°, so exactly one of the four goes at least one
  cell right and zero or more down. Pair each tree with the trees at the other end of such a side and
  look up the remaining two corners. Each square is found once. Part one allows only sides that go
  0 down. The bounds on `down` and `right` keep both corners on the map. At worst O(t²) for t trees.
- **Best = reference:** part two takes about 0.7 ms, under the millisecond from which a best variant
  is considered.

## What Swift brought

- **`for … in … where`** states the condition of a search next to its loop: the four corners in the
  naive version, "only trees further right" in the reference.
- **A range with its end before its start traps** (`1..<0`), where a loop in Go or an empty range in
  Rust does nothing. In the reference the upper bound of `0...min(…)` is never negative, as every term is at least 0.
- **A flat array hides a wrong column:** column −1 reads the end of the row above instead of
  trapping. The bounds of the search prevent it, and two small maps in the tests check it.
- **`input.utf8` is not an array.** Copying it with `Array(input.utf8)` before splitting made part one
  about 1.6× faster (below); the rows are then slices of an array instead of a `String`.

## Measurements

One call on the real input, parsing included, `bench 3`. Swift 6.4, Apple M4 Pro, load average about 6
(other work running), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive | 0.38 ms | 23 ms |
| **reference** | **64–71 µs** | **0.65–0.67 ms** |
| rejected: reference, splitting `input.utf8` directly | 111–113 µs | 0.65–0.70 ms |

The two reference rows were run alternately, three times each. In part two the difference is within
the noise.

## Rejected attempts

- **Splitting `input.utf8` directly**, as on day 1: see above. The copy costs one word of code.

Not tried: bit masks per row, column and diagonal with a popcount, as in Rust's best variant. The
Rust notes measure about 3× over the reference in part two, but it needs three views of the map and
wide words, and the reference is already below a millisecond. Also not tried: finding the first tree
to the right through a prefix count, as in Go, instead of skipping the trees before it.

## Tests

`make test FILTER=Day03Tests`: the example; rotated squares; a rectangle, a parallelogram and a
square without one corner; squares that would only close round the edge of the map; full maps of
several shapes against a formula; maps without trees; empty input; blank lines, `\r\n` and spaces;
malformed maps, one of them ragged with a huge bounding box (the row lengths are checked before the
cells are reserved); 500 seeded random maps of up to 12 × 12 cells on which both versions agree.

Checked by breaking the reference in three ways: a side one cell too short at the edge of the map and
a tree paired with itself fail several tests; without the bound at the left edge the test process
traps.
