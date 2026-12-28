# Day 3: Foggy Forest (Elixir)

Solution: [`day03.ex`](../lib/aoc/day03.ex) · best: [`day03/best.ex`](../lib/aoc/day03/best.ex) · tests:
[`day03_test.exs`](../test/aoc/day03_test.exs) · other languages: [Rust](../../rust/docs/day03.md),
[Go](../../go/docs/day03.md), [Swift](../../swift/docs/day03.md), [Kotlin](../../kotlin/docs/day03.md),
[Python](../../python/docs/day03.md), [Elm](../../elm/docs/day03.md), [Ruby](../../ruby/docs/day03.md),
[Rattle](../../rattle/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a map of trees (`#`) and ground (`.`). Count the squares, of any size, with a tree in each of their four
corners. Part one: only squares parallel to the map. Part two: squares at any rotation, their corners still on cells.

The rows are the words of the input, so blank lines, `\r\n` and blanks around a row are ignored, and a blank inside a
row ends it: `## ##` is a map of two rows. A map without trees has 0 squares. Errors, as in Swift and Kotlin:

- no rows at all: `:no_answer` (Ruby gives 0);
- rows of different lengths (a missing cell is not taken for ground), or a cell other than `#` and `.`: `:malformed`.

`:unsupported` never happens.

## Solution

In each version both parts are one function; part one only narrows its search.

- **Naive:** every square touches each side of the upright box around it at the same offset along the side. Tries every
  box on the map with every offset (part one: only 0) and looks up the four corners. For an n × n map O(n³) and O(n⁴).
  It counts by another rule than the reference but shares the parser, which the tests check against fixed answers.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Walking round a square, each side
  is the previous one turned by 90°, so exactly one of the four goes right and not up. Pair each tree with the trees at
  the other end of such a side, from the sorted tree columns of each row, and look up the other two corners in a
  `MapSet` of cells. Each square is found once. Part one allows only sides that go 0 down. Only sides whose square
  stays on the map are tried. At worst O(t²) for t trees.
- **Best, part two:** the same search, but a cell is looked up in a tuple of rows, each a tuple of bytes. `elem/2` needs
  no hash and no `{row, column}` tuple. 1.8 to 2.0× faster. Part one takes under a millisecond: best = reference.

## What Elixir and the BEAM brought

- **The lookup is a function.** `count_squares/3` gets `tree?` as an argument, so the best version is only another
  lookup, about ten lines. The call through a function costs some time (below).
- **Clauses instead of `break` and `continue`:** `count_sides` has one clause that skips the trees up to the first
  corner, one that counts, and one for everything beyond the last useful column or the end of the list.
- **`for … reduce: 0`** nests the loops and the conditions of the naive version without an accumulator to carry.
- **A range counts down when its end is before its start:** `1..0` is 1, 0. The naive version writes `//1` for the size
  of a box, as there is none at the last row or column. The other ranges here never end before their start.
- **A `MapSet` hides a missing bound.** A cell off the map is just not in the set, so without the bound at the left edge
  the reference still answers correctly. `elem/2` raises, and so the tests of the best version catch it.

## Measurements

One warm call on the real input, parsing included. Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average about 7.5
(other work running), so **provisional**. Reference and best in turns, two rounds; the naive version ran once:

| Version | Part one | Part two | First call (part one, two) |
|---|---|---|---|
| naive | 24.6 ms | 814 ms | 28 ms, 820 ms |
| **reference** | **473–491 µs** | **8.2–8.3 ms** | 4–5 ms, 12–13 ms |
| **best** | = reference | **4.2–4.5 ms** | 6–7 ms |

Parsing together with building the set took 0.21 ms, so nearly all of part two is the search.

## Rejected attempts

Part two. Each variant here had a copy of the search with its lookup written into it, and so had the reference
(8.1–8.2 ms). Two rounds in turns, load average about 7. Their answers were checked on the real input only:

| Variant | Time |
|---|---|
| a tuple of rows, search copied | 3.5–3.8 ms |
| the joined text of the rows with `:binary.at/2` | 4.1–4.2 ms |
| bit masks by row, column and diagonal | 5.7–5.8 ms |

- **Copying the search** instead of passing it a function: 3.5–3.8 ms against 4.2–4.9 ms with the tuple, 8.1–8.2 ms
  against 8.2–9.3 ms with the `MapSet` (all runs of the day). One search for both is worth more here than that.
- **`:binary.at/2`** needs no conversion of the rows, but is slower than the tuple.
- **Bit masks**, as in Rust's best variant: for a tree and a number of rows down, the other three corners lie on one
  row, one column and one diagonal, so `&&&` of three shifted integers checks all sides at once. An integer of any size
  needs no windows across words, so it is short, about 20 lines, and the bounds come for free. Still it is slower than
  the tuple. The likely reason is that integers beyond 60 bits live on the heap, so every shift makes a new one; this
  was not profiled. In Rust the masks are the fastest version.

Not tried: starting at the first tree to the right through a prefix count, as in Go, instead of skipping the trees
before it.

## Tests

`make test FILTER=day03`: the example; tilted squares in both mirror images; a rectangle, a parallelogram, a rhombus and
a square without one corner; squares that would reach over an edge; full maps of several shapes against a formula; maps
without trees; empty input; blank lines, `\r\n` and blanks; malformed maps, among them ragged ones, one with a huge
bounding box, and invalid UTF-8; 500 seeded random maps of up to 12 × 12 cells and 5 of more than 32 rows, on which all
versions agree; the accepted answers.

Checked by breaking the search that reference and best share:

- a corner in the wrong column for tilted squares: the tilted squares, the random maps and the accepted answers fail;
  the example does not notice;
- the last useful column one too small: the example, the full maps, the random maps and others fail;
- a tree paired with itself: nearly all tests with a map fail;
- no bound at the left edge: only the best version fails, by raising;
- no check of the row lengths: only the two tests of malformed maps fail.
