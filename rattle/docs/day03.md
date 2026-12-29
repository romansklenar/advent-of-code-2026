# Day 3: Foggy Forest (Rattle)

Solution: [`day03/src/main.rt`](../day03/src/main.rt) · other languages:
[Rust](../../rust/docs/day03.md), [Go](../../go/docs/day03.md), [Swift](../../swift/docs/day03.md),
[Kotlin](../../kotlin/docs/day03.md), [Python](../../python/docs/day03.md),
[Elixir](../../elixir/docs/day03.md), [Elm](../../elm/docs/day03.md),
[Ruby](../../ruby/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a rectangular map of trees (`#`) and ground (`.`). Count the squares whose four corners
are all trees: in part one only squares with sides along the grid, in part two squares at any
rotation (corners still on grid points). Each square counts once, whatever corner you start from.
An unknown character or rows of different widths are malformed input (`Error::Input`); a map with
no rows has no map to measure and no answer (`Error::NoAnswer`). The rows are the input's words
split at whitespace (`split_whitespace`), as in the Go and Ruby ports, so `\r\n` line ends, blank
lines and spaces around a row are ignored.

## The Rattle solution

The parser keeps a `Vec<bool>` grid and, per row, the columns of its trees in increasing order.
Each square is counted once, from its one side that points right and not up; that side's first
corner is paired with the trees to its right in the rows at or below it, and the other two corners
are looked up in the grid (the reference's pruned search,
[`docs/algorithms.md`](../../docs/algorithms.md)). Only pairs whose square stays on the map are
tried, so the lookups never leave the grid. Part one is the same search with the side along a row.
A test checks both parts against the plain all-pairs count (every ordered pair of trees, divided by
four) on pseudo-random maps. Part one is O(Σ k²) over rows of k trees; part two O(t²) for t trees
in the worst case, far fewer pairs in practice. The count is below t², so it needs no overflow
check and `Error::Unsupported` is never built.

**Best variant:** best = reference, no `best.rt`. Rejected: all ordered pairs of trees with a
bounds-checked lookup (O(t²) in both parts), about 50× slower on part one and 3× on part two. The
Rust port's bit masks are faster but need wide words and popcount. Times:
[`docs/benchmarks.md`](../../docs/benchmarks.md).

## Rattle notes

- `usize` coordinates throughout (the bounds keep every corner on the map, so nothing goes
  negative), a `Vec<bool>` and a `Vec<Vec<usize>>`; a small `struct` with one method.
- The tests write the 7 × 7 full map out as a literal rather than use `str::repeat`.
- The proved build (`scripts/check.sh`, compiler `3237c14`, `o3 = True`) gives a verdict, its tests
  pass under `rattle_test`, and both answers match `data/answers.txt`.
