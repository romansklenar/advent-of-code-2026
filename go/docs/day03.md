# Day 3: Foggy Forest (Go)

Solution: [`day03/day03.go`](../day03/day03.go) · tests and benchmarks:
[`day03/day03_test.go`](../day03/day03_test.go) · other languages: [Rust](../../rust/docs/day03.md),
[Swift](../../swift/docs/day03.md), [Kotlin](../../kotlin/docs/day03.md),
[Python](../../python/docs/day03.md), [Elixir](../../elixir/docs/day03.md),
[Elm](../../elm/docs/day03.md), [Ruby](../../ruby/docs/day03.md),
[Rattle](../../rattle/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a rectangular map of trees (`#`) and ground (`.`). Part one: count the squares whose
four corners are trees and whose sides are parallel to the map. Part two: the same, but the
squares may be rotated by any angle (the corners still lie on grid cells). An empty input has no
answer (`aoc.ErrNoAnswer`); a map without trees has 0 squares; ragged rows or other characters are
malformed (`aoc.ErrInput`).

## The Go solution

`parse` builds a row-major `[]bool` grid, the list of trees in row-major order and a prefix count
`before` over the cells: `before[i]` is the number of trees in the first `i` cells (row-major), so
the trees of row `r` in columns `a … b` are the slice `trees[before[r·W+a] : before[r·W+b+1]]`,
found in O(1). It counts the `#` first, so the tree list is allocated once.

- **Part one, naive** (`PartOneNaive`): every cell as the top-left corner, every size, check the
  four corners. O(H·W·min(H, W)).
- **Part one, optimised** (`PartOne`): two trees in the same row, `s` apart, are the top side of a
  square exactly when the row `s` lower has trees in the same two columns. O(Σ k²) over the rows
  with k trees each. This is the `dr = 0` case of part two's search below, so both call the same helper, `squares(maxDrop)`: `PartOne` with `maxDrop = 0`,
  `PartTwo` with the map height.
- **Part two, naive** (`PartTwoNaive`): every ordered pair of trees `p → q` as a side, the other
  two corners are `p` and `q` moved by the side turned by 90° (`(dc, −dr)`), looked up in a
  `map[point]bool`. Each square is found once per side, so divide by 4. O(T²) map lookups.
- **Part two, optimised** (`PartTwo`): every square has exactly one side `p → q` with `dc > 0` and
  `dr ≥ 0` whose square lies on the turned side, so each square is counted once without the
  division. For a tree `p` only the trees `q` whose other corners stay on the map are visited:
  rows `p.r … p.r + p.c` (otherwise a corner falls off the left edge) and in row `r` the columns
  `p.c + 1 … p.c + (H − 1 − r)` (otherwise one falls off the bottom), one slice of the tree list
  through the prefix count. Inside these bounds the grid lookups need no bounds checks. Still
  O(T²) in the worst case, far fewer pairs in practice.

## Best variant

The code is unchanged since before the shared reference: the reference algorithm was already
Go's own, so **best = reference** (`PartOne`/`PartTwo`; no `best.go`). The "best per language"
benchmark uses the `optimised` sub-benchmarks.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench -benchmem -count 3`, load average ≈ 20 (other agents running in parallel), so **provisional**:

| Version | Part one | Part two | Allocations |
|---|---|---|---|
| naive | 0.68–0.84 ms | 25–30 ms | 6 / 11 |
| optimised, binary search (before) | 56–60 µs | 0.92–1.02 ms | 6 |
| **optimised, prefix count** (load 6.7–7.5, see below) | **45.0–45.4 µs** | **0.40 ms** | 5 |

After the prefix count (below), `-count 3`, load 6.7–7.5: optimised part one **45.0–45.4 µs**,
part two **0.40 ms**, 5 allocations and 127 kB (before: 6 and 59 kB); naive 0.47 ms / 18.0 ms.

Steps and rejected attempts:

- Part two over all pairs `q` after `p` with a bounds-checked `tree(r, c)` lookup: 1.77 ms (load
  ≈ 8). Restricting `q` to the rows and columns whose corners stay on the map: 1.11 ms (load ≈ 12).
  These are two separate runs (the naive version went from 18 to 37 ms between them), so the
  size of the gain is uncertain; the table above puts this version (binary search) at ≈ 1 ms, and
  the prefix count below brought it to 0.40 ms.
- The first parser appended to each row's column list and to the tree list: 644 allocations,
  134 kB. Counting the trees first: 6 allocations, 59 kB; part one 115–170 µs → 55–160 µs in an
  interleaved A/B run (load 12–20, very noisy), part two within noise.
- **Prefix count instead of binary search, one helper for both parts** (adopted; idea seen in
  community solutions, see [community.md](community.md), and named as the next step in the
  profile below). Old and new in one test binary, 1 s runs alternated old/new, load 6.4–7.0:

  | `before` as | part one old → new | part two old → new | memory |
  |---|---|---|---|
  | `[]int` (5 rounds) | 42–43 → 49–52 µs | 0.73–0.78 → 0.41–0.44 ms | 59 → 208 kB |
  | **`[]int32`** (4 rounds) | 42–44 → 45–47 µs | 0.73 → **0.40–0.41 ms** | 59 → 127 kB |

  Part two is ≈ 44 % faster: no search per (tree, row), and the end of the column range is a
  second lookup instead of a `break`. Part one pays for building the table it hardly needs
  (+3 µs, ≈ 7 %, with `int32`; +8 µs with `int`), which we accept for the simpler code: one search
  shared by both parts, no per-row column lists. `day03.go`: 164 → 159 lines (5 of them the `int32` guard in `parse`).
- Not tried: bit masks per row, column and diagonal with popcount (the final Rust version,
  0.3 ms there). Worth it only if part two had to go well below a millisecond.

For comparison, from their docs of 2026-12-13, before the shared references (current numbers: `docs/benchmarks.md`): 
Rust 18.8 µs / 313 µs, Ruby + YJIT 435 µs / 8.41 ms, 185 µs / 4.56 ms (its `_fast` variants).

## Profiling

Profiles of the optimised benchmarks (`go test ./day03 -bench /optimised -cpuprofile …
-memprofile …`, the same as `make profile DAY=03` but written to a temporary directory, since other
agents profile in the same tree):

- With the first parser: `PartTwo`'s own loop and `slices.BinarySearch` 17 % each of the CPU
  samples, `parse` 16 %, and about 30 % in the runtime (`kevent`, `madvise`: the garbage collector
  returning memory), which is what made us count the trees first.
- With the counting parser and the binary search (load ≈ 23): `slices.BinarySearch` 24 % (flat),
  `PartTwo`'s own loop 16 %, `parse` 22 % cumulative (of it `strings.Fields` 11 %),
  `runtime.kevent` 20 %; `madvise` is gone. The binary search per (tree, row) was then the
  largest single item, which led to the prefix count above (not re-profiled since). Heap: 95 % of
  the allocated bytes in `parse` (the grid and the lists), the rest `strings.Fields`.

## Tests

`go test ./day03 -v`: the example from `data/examples` (part one), six small maps from the
statement for each part (including the full 5 × 5 and 7 × 7 grids), empty input (`ErrNoAnswer`),
maps without trees and with a single row, a rectangular map with `\r\n`, ragged rows and other
characters rejected, part two ≥ part one on random maps, 300 random maps (1–14 × 1–14, random
density) where the optimised versions must agree with the naive ones, and the accepted answers on
the real input (skipped without it). Ending the column slice one cell early (`before[r·W+last]`
instead of `+ 1`) turns the tests red.

Integer range: the number of squares is below T² ≤ (H·W)², so `int` (64-bit) is far from its
limit for any map that fits in memory. The prefix count is `int32` and holds tree counts up to T;
`parse` refuses a map with more than 2³¹ − 1 trees (`aoc.ErrUnsupported`). That guard is not tested: such a map would
need gigabytes of input.
