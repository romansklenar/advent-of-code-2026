# Day 3: Foggy Forest

Solution: [`src/bin/03.rs`](../src/bin/03.rs) · benchmark: [`benches/day03.rs`](../benches/day03.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A map of trees (`#`) and ground (`.`). Part one counts the axis-aligned squares (any size) with a
tree in each corner; part two counts such squares at any rotation (a side is any integer vector,
e.g. "2 right, 1 down"). The examples include a full 5 × 5 grid (30 axis-aligned squares) and a
full 7 × 7 grid (196 squares at any rotation). Our answers are in `data/answers.txt`.

**Counting every square once:** walking round a square, its sides as (right, down) steps are
`(a, b)`, `(-b, a)`, `(-a, -b)` and `(b, -a)`. Exactly one of them has `a >= 1` and `b >= 0`, so a
square counted only from that side is counted once. From its first corner (`row`, `col`) the other
corners are (`row + b`, `col + a`), (`row + a`, `col - b`) and (`row + a + b`, `col + a - b`).
Axis-aligned squares are those with `b = 0`. A full n × n grid has n²(n² − 1)/12 squares.

## Reference algorithm (since 2026-12-19)

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), the portable form of
the row-pair search (Go and Ruby):

- **Parse** into a row-major `bool` grid plus the sorted tree columns of each row.
- **Count** (`Forest::count_squares(max_down)`): every tree is paired with the trees to its right
  in rows `row + b`, `b = 0 ..= min(max_down, col, height − 1 − row)` (`b <= col` keeps the left
  corner on the map), and the other two corners are looked up in the grid. Candidates come in
  column order, so the first one whose square leaves the map at the bottom ends that row. Part one
  is `max_down = 0` (pairs within a row), part two `max_down = height`. The work is the number of
  tree pairs visited, O(trees²) at worst.

**Contract** (as in the Go and Rattle ports): rows are words separated by any whitespace; all rows
equally long, only `#` and `.`. A ragged row or an unknown cell is malformed and an empty input
has no map: all give `None` (an empty input gave `Some(0)` before). A map without trees has 0
squares.

**Naive twins** (test oracles): part one tries every tree as the top-left corner with every side
length; part two every tree with every side vector `(a, b)`, `a >= 1`, `b >= 0`, that keeps the
square on the map. Both O(trees × size) / O(trees × size²) with grid lookups.

## Best variant (`best::part_one_best`, `best::part_two_best`)

For the "best per language" benchmark the earlier optimised version lives on in `pub mod best`
after the reference code in `src/bin/03.rs`, restored from commit `90e72ff` (`git show
90e72ff:rust/src/bin/03.rs`, its notes and rejected attempts in `git show
90e72ff:rust/docs/day03.md`). It keeps each row as 64-bit masks, parsed eight cells at a time
(SWAR), and reads tree columns from the set bits. Where it differs from the reference:

- part one: the same row-pair idea, but on bit masks (two bit lookups per pair);
- part two: a different algorithm. The map is also stored by columns and by diagonals, so for a
  tree and a row offset `b` the three other corners lie on one row, one column and one diagonal,
  and 64 side lengths `a` are checked at once with `popcount(row & column & diagonal)`;
- wide words, popcount and `u128` shifts are not portable (Ruby would need bignums), which is why
  the reference uses the pair search on a `bool` grid;
- input contract: rows end at `\n` (a trailing `\r` is dropped), so a space inside a row is
  malformed (the reference splits at any whitespace); an empty input is an empty map with
  `Some(0)` squares (the reference: `None`).

Only the parts that win are kept: the intermediate bitset of row pairs (`count_squares`) and the
mask-free `count_rotated_pairs` are left in the history. Its tests (`best::tests`) cover the
statement's maps, the SWAR row parser, malformed input, the full-grid formula and generated maps
(across the 64- and 128-column word boundaries) on which it must agree with the naive twins.

## Measurements

Criterion `--quick`, real input. The best version was measured before the change (load
average about 6.6), the naive and the reference one after it while other agents were busy (load
average 13–46), so compare the naive and reference rows with each other and the rest only roughly:

| Version | `part_one` | `part_two` |
|---|---|---|
| naive | 98 µs | 2.69 ms |
| best: bit-mask rows (pairs / popcount) | 11.9 µs | 202 µs |
| **reference** (row pairs on a `bool` grid) | **51 µs** | **675 µs** |

History in short: the bitset parser and per-row-pair popcount made part one about 4× faster than
the naive corner search; in part two the row-pair search was about 4× and the masks about 11×
faster than the naive search.

## Tests

`cargo test --bin 03`: the ten part-one and eight part-two maps from the statement, the full-grid
formula for n = 1 … 12, malformed maps (ragged, unknown cell, empty), and generated maps of
different shapes and densities on which the reference must match the naive twins.
