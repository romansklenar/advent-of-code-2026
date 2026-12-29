# Day 3: Foggy Forest (Ruby)

Solution: [`lib/advent_of_code/day03.rb`](../lib/advent_of_code/day03.rb) · tests:
[`test/day03_test.rb`](../test/day03_test.rb) · benchmark: [`bench/day03.rb`](../bench/day03.rb) · other
languages: [Rust](../../rust/docs/day03.md), [Go](../../go/docs/day03.md),
[Swift](../../swift/docs/day03.md), [Kotlin](../../kotlin/docs/day03.md),
[Python](../../python/docs/day03.md), [Elixir](../../elixir/docs/day03.md),
[Elm](../../elm/docs/day03.md), [Rattle](../../rattle/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a map: a grid of trees (`#`) and open ground (`.`). We count groups of four trees on
the corners of a square. Part 1: only squares with horizontal and vertical sides (of any size).
Part 2: squares at any rotation (a side is any integer vector, e.g. "2 right, 1 down").

Contract (since 2026-12-19, as in the other ports): a row of another length than the first or a
character other than `#` and `.` raises `ArgumentError`; blank lines, surrounding spaces and `\r\n`
are skipped; an empty map has 0 squares.

## Algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)). Walking round a
square, each side is the previous one turned by 90°, so of the four sides as (right, down) steps
**exactly one** has right ≥ 1 and down ≥ 0. Counting each square only from that side counts it
once, with no division and no set of found squares (the crisp form of the proof is from another
solver, raul-glezz). So every tree is paired with the trees at or below its row and to its right,
and the other two corners are looked up in the map. Grid-aligned squares are the case down = 0, so
both parts share `count_squares(rows, tilted:)`. The tree columns of a row are found with
`byteindex`, which skips the ground in C; candidates come in column order, so the first one whose
square leaves the map ends the search. A corner off the map is no tree (`tree?`).

Complexity: O(Σ over trees and down of the trees in row `row + down`); part 1 only pairs trees in
the same row. Memory O(height + trees).

## Best variant

`part_one_best` / `part_two_best`: the same search with `while` loops and counters instead of `sum`
and `each` blocks (the `part_*_fast` twins of 2026-12-09 to 2026-12-19), sharing `read_map` and
`tree?`. Measured 2026-12-19, our own warm loop (median per call) under CRuby + YJIT, best and
reference alternating in one process on the real input, load average 3.8–4.9, so provisional:
part 1 0.41 → 0.21 ms (2.0×), part 2 8.6 → 5.0 ms (1.7×).

## Naive version

The trees as a set of `[row, col]` pairs, read cell by cell, so it also checks the `byteindex`
parser. `part_one_naive` tries every tree as the top-left corner of every size (O(trees × height));
`part_two_naive` tries every ordered pair of trees as a side and divides by 4 (O(trees²)).

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | 112.91 ms | 1.04 ms | 342.0 µs |
| 2 | 855.23 ms | 18.00 ms | 7.50 ms |

Against the naive version the reference is 109× and 48× faster, the best variant 330× and 114×.

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, YJIT, benchmark-ips, real input, 2026-12-09, load average ≈ 5 (preliminary; compare
the ratios within one run).

| Version | Part 1 | Part 2 | |
|---|---|---|---|
| naive: set of `[r, c]`, all sizes / all pairs | 39.5 ms | 277.8 ms | |
| one side per square + pairs of trees, parser `(0...size).select` | 867 µs | 8.77 ms | |
| the same, parser via `byteindex` | 435 µs | 8.41 ms | 91× and 33× faster than naive |

The parser was 54 % of part 1 in the profile. Row parsers over all rows of the input:

| Row parser | Time |
|---|---|
| `columns << col while (col = row.byteindex("#", col + 1))` (kept) | 68 µs |
| the same with `index` | 75 µs |
| `row.size.times.select { getbyte == 35 }` | 459 µs |
| `(0...row.size).select { getbyte == 35 }` | 488 µs |
| `each_char.with_index.filter_map` | 1.39 ms |

## Rejected

Part 2 unless stated otherwise:

| Attempt | Time | Why rejected |
|---|---|---|
| `while` loops instead of `sum`/`each` (no blocks) | 5.67 ms (vs. 8.45 ms) | manual indices and counters: the best variant, not the reference |
| `tree?` inlined into the condition | 8.01 ms (vs. 8.45 ms) | 5 %, not worth losing a named idea |
| find the start in the row with `bsearch_index` | 15.7 ms (vs. 8.0 ms) | `bsearch` with a block costs more than skipping a few trees |
| precomputed "trees right of a column" (shared array slices) | 11.1 ms (vs. 8.39 ms) | a slice per cell costs more than it saves |
| index table "first tree to the right" | 12.6 ms (vs. 8.39 ms) | the same |
| `count { right.between?(...) && ... }` without `break` | 26.0 ms | cannot stop early |
| walk pairs of rows, then pairs of trees | 14.7 ms | more passes, no early exit |
| bit masks as Integer (like the final Rust version), popcount via `to_s(2).count("1")` | 11.3 ms | masks wider than 62 bits are Bignums: every shift and `&` allocates |
| part 1: pairs of rows as Integer masks | 980 µs (vs. 867 µs) | slower, Bignums, and it would split the shared method |

Readable alternatives to close the gap to `while` (2026-12-12): `each` + `count +=` (part 1 324 µs,
part 2 7.89 ms, vs. 441 µs and 8.63 ms) and a `while` inner loop only (408 µs, 7.18 ms); neither
closes it, so the nested `sum`s stay. The guard in `tree?` that makes any corner safe cost 1–4 %.

## Tests

`test/day03_test.rb`, every version of each part: the example and all maps from the puzzle, full
n × n grids against a closed formula, maps without squares (including empty input), corners off
the map (`tree?` directly), `\r\n`, malformed maps (`ArgumentError`), and 100 random maps
(`Random.new(2026)`) where every version must agree with the naive one.

## Spinel

Compiles without changes and gives CRuby's answers (2026-12-09, again after the 2026-12-12
readability pass; again on the current code in the 2026-12-19 run of
[`../../docs/benchmarks.md`](../../docs/benchmarks.md), which checks the answers). All numbers are
coordinates and square counts, far from 2⁶³.
