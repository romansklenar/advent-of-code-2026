# Day 3: Foggy Forest (Go)

Solution: [`day03/day03.go`](../day03/day03.go) · tests and benchmarks:
[`day03/day03_test.go`](../day03/day03_test.go) · other languages:
[Rust](../../rust/docs/day03.md), [Ruby](../../ruby/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a rectangular map of trees (`#`) and ground (`.`). Part one: count the squares whose
four corners are trees and whose sides are parallel to the map. Part two: the same, but the
squares may be rotated by any angle (the corners still lie on grid cells). An empty input has no
answer (`aoc.ErrNoAnswer`); a map without trees has 0 squares; ragged rows or other characters are
malformed (`aoc.ErrInput`).

## The Go solution

`parse` builds a row-major `[]bool` grid, the list of trees in row-major order and, per row, the
ascending columns of its trees. It counts the `#` first, so the tree list and the column lists
(sub-slices of one array) are allocated once.

- **Part one, naive** (`PartOneNaive`): every cell as the top-left corner, every size, check the
  four corners. O(H·W·min(H, W)).
- **Part one, optimised** (`PartOne`): two trees in the same row, `s` apart, are the top side of a
  square exactly when the row `s` lower has trees in the same two columns. O(Σ k²) over the rows
  with k trees each (our map: 1,332 trees in 141 rows).
- **Part two, naive** (`PartTwoNaive`): every ordered pair of trees `p → q` as a side, the other
  two corners are `p` and `q` moved by the side turned by 90° (`(dc, −dr)`), looked up in a
  `map[point]bool`. Each square is found once per side, so divide by 4. O(T²) map lookups, here
  1.77 million pairs.
- **Part two, optimised** (`PartTwo`): every square has exactly one side `p → q` with `dc > 0` and
  `dr ≥ 0` whose square lies on the turned side, so each square is counted once without the
  division. For a tree `p` only the trees `q` whose other corners stay on the map are visited:
  rows `p.r … p.r + p.c` (otherwise a corner falls off the left edge) and in row `r` the columns
  `p.c + 1 … p.c + (H − 1 − r)` (otherwise one falls off the bottom), found by
  `slices.BinarySearch` in the row's column list. Inside these bounds the grid lookups need no
  bounds checks. Still O(T²) in the worst case, far fewer pairs in practice.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The valid cross-language table, measured sequentially after review: [`benchmarks.md`](benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input (141 × 141), `go test -bench -benchmem
-count 3`, load average ≈ 20 (other agents running in parallel), so **provisional**:

| Version | Part one | Part two | Allocations |
|---|---|---|---|
| naive | 0.68–0.84 ms | 25–30 ms | 6 / 11 |
| **optimised** | **56–60 µs** | **0.92–1.02 ms** | 6 |

Steps and rejected attempts:

- Part two over all pairs `q` after `p` with a bounds-checked `tree(r, c)` lookup: 1.77 ms (load
  ≈ 8). Restricting `q` to the rows and columns whose corners stay on the map: 1.11 ms (load ≈ 12).
  These are two separate runs (the naive version went from 18 to 37 ms between them), so the
  size of the gain is uncertain; the final table above puts the optimised version at ≈ 1 ms.
- The first parser appended to each row's column list and to the tree list: 644 allocations,
  134 kB. Counting the trees first: 6 allocations, 59 kB; part one 115–170 µs → 55–160 µs in an
  interleaved A/B run (load 12–20, very noisy), part two within noise.
- Not tried: bit masks per row, column and diagonal with popcount (the final Rust version,
  0.3 ms there). Worth it only if part two had to go well below a millisecond.

For comparison: Rust 18.8 µs / 313 µs, Ruby + YJIT 435 µs / 8.41 ms (final), 185 µs / 4.56 ms
(its `_fast` variants), from their docs.

## Profiling

Profiles of the optimised benchmarks (`go test ./day03 -bench /optimised -cpuprofile …
-memprofile …`, the same as `make profile DAY=03` but written to a temporary directory, since other
agents profile in the same tree):

- With the first parser: `PartTwo`'s own loop and `slices.BinarySearch` 17 % each of the CPU
  samples, `parse` 16 %, and about 30 % in the runtime (`kevent`, `madvise`: the garbage collector
  returning memory), which is what made us count the trees first.
- With the final parser (load ≈ 23): `slices.BinarySearch` 24 % (flat), `PartTwo`'s own loop
  16 %, `parse` 22 % cumulative (of it `strings.Fields` 11 %), `runtime.kevent` 20 %; `madvise`
  is gone. The binary search per (tree, row) is now the largest single item; a linear skip or a
  "first tree right of column" table would be the next thing to try. Heap: 95 % of the allocated
  bytes in `parse` (the grid and the lists), the rest `strings.Fields`.

## Tests

`go test ./day03 -v`: the example from `data/examples` (part one), six small maps from the
statement for each part (including the full 5 × 5 and 7 × 7 grids), empty input (`ErrNoAnswer`),
maps without trees and with a single row, a rectangular map with `\r\n`, ragged rows and other
characters rejected, part two ≥ part one on random maps, 300 random maps (1–14 × 1–14, random
density) where the optimised versions must agree with the naive ones, and the accepted answers on
the real input (skipped without it).

Integer range: the number of squares is below T² ≤ (H·W)², about 4 × 10⁸ for our map, so `int`
(64-bit) is far from its limit.
