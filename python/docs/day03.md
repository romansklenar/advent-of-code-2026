# Day 3: Foggy Forest (Python)

Solution: [`aoc/day03.py`](../aoc/day03.py) · tests: [`tests/test_day03.py`](../tests/test_day03.py) · other
languages: [Rust](../../rust/docs/day03.md), [Go](../../go/docs/day03.md), [Swift](../../swift/docs/day03.md),
[Kotlin](../../kotlin/docs/day03.md), [Elixir](../../elixir/docs/day03.md), [Elm](../../elm/docs/day03.md),
[Ruby](../../ruby/docs/day03.md), [Rattle](../../rattle/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a map of trees (`#`) and ground (`.`). Count the squares, of any size, with a tree in each of their four
corners. Part one: only squares parallel to the map. Part two: squares at any rotation, their corners still on cells.

The rows are the words of the input, so blank lines, `\r\n` and spaces around a row are ignored, as in the other ports.
A map without trees has 0 squares. Errors:

- no rows at all: `NoAnswer` (Ruby gives 0);
- rows of different lengths, or a cell other than `#` and `.`: `Malformed`.

`Unsupported` never happens. Go refuses a map with more than 2³¹ − 1 trees; Python has no such limit.

## Solution

In each version both parts are one function; `tilted` only widens its search.

- **Naive:** every square touches each side of its upright bounding box with one corner, all four at the same offset
  along the side. Tries every box on the map and every offset (part one: only 0) and looks at the four cells. O(n³) and
  O(n⁴) on an n × n map. It counts by another rule than the reference and shares only the parser, which tests with fixed
  answers check.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Walking round a square, each side
  is the previous one turned by 90°, so exactly one of the four goes right and not up. Pairs each tree with the trees at
  the other end of such a side, from the sorted tree columns of each row, and looks up the other two corners. Each square
  is found once. Part one allows only sides that go 0 down. O(t²) for t trees at worst.
- **Best = reference.** Part two takes over 10 ms, but no variant came near twice its speed (below).

## What Python brought

- **The rows stay strings.** `rows[row][column]` is the lookup; there is no grid to build.
- **A negative index does not fail.** Without its bound at the left edge the search reads column −1 from the end of the
  row and counts squares that do not exist. `min(left + 1, …)` prevents it, and a test has maps made for this.
- **Chained comparison** says "all four corners are trees" in one expression, and stops at the first that is not. With
  `"#"` at its end instead of its start it first compares the corners with each other, where ground equals ground: about
  2.5× slower in part two of the naive version (2.58 s against 1.01 s, not run in turns).
- **Integers of any width** make bit masks short to write, without the joining of words that Rust and Kotlin need. They
  are not fast enough here.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 1.49 ms | 1.19 ms |
| two | **reference** | 27.19 ms | 20.17 ms |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `bench --one`. Python 3.15, JIT off, Apple M4 Pro, load average 10 to
14 (other work running), so **provisional**:

| Version | Part one | Part two | First call (part one, two) |
|---|---|---|---|
| naive | 54.8 ms | 1 015 ms | 52 ms, 1 011 ms |
| **reference** | **0.76 ms** | **14.3 ms** | 0.8 ms, 14.3 ms |

Variants of part two, in turns with the reference, two rounds, load average about 10:

| Variant | Time | Against the reference |
|---|---|---|
| **the reference itself** | **15.2–16.7 ms** | |
| slice of the columns in reach, by `bisect_right` | 13.3–13.7 ms | 1.1 to 1.2× faster |
| the whole map as one integer | 11.4–14.6 ms | 1.0 to 1.5× faster |
| masks by row, column and diagonal | 14.3–14.4 ms | 1.1 to 1.2× faster |

One run of the reference and one of the whole-map variant were `NOT STEADY`.

## Rejected attempts

All three gave the accepted answer; they were not tested beyond that.

- **`bisect_right`** finds the trees in reach instead of skipping those before them and stopping after them. The gain is
  small, and the two bounds are harder to read than the `continue` and `break`.
- **The whole map as one integer**, each row padded to twice the longer side so that a shift never reaches the next row.
  For every possible side, `sides = trees & (trees >> side)` has a bit for each tree with another at the end of that side,
  and `(sides & (sides >> turned)).bit_count()` counts the squares. It has a shorter search than the reference, but it is
  not the shared algorithm, and too little faster to be a best variant. Its time does not depend on the number of trees,
  so on a denser map it should win clearly (a guess, not measured).
- **Masks by row, column and diagonal**, the idea of Rust's best variant: for a tree and a number of rows down, the other
  three corners lie on one row, one column and one diagonal, and `bit_count()` of the three masks counts all sides at
  once. About 3× faster in Rust and Kotlin, hardly at all here. Probably each shift and `&` makes a new integer object,
  which costs about as much as visiting the few trees of the row (not profiled).

## Tests

`make test FILTER=day03`: the example; tilted squares in both mirror images; a rectangle, a parallelogram, a rhombus and
a square without one corner; squares that would only close round an edge of the map; full maps of several shapes against a
formula; maps without trees; empty input; blank lines, `\r\n` and spaces; ragged maps and unknown cells; 500 seeded random
maps of up to 12 × 12 cells, some empty or ragged, on which both versions agree, and on more than 100 of which the parts
differ; the accepted answers.

Checked by breaking the reference or the parser:

- no bound at the left edge: the edge test, the full maps, the random maps and the accepted answers fail;
- a side one cell too short at the lower edge, or a tree paired with itself: the example, the full maps, the random maps
  and others fail;
- the fourth corner in the wrong column: the example still passes; the tilted squares, the random maps and the accepted answers fail;
- no check of the row lengths: only the test of malformed maps fails.
