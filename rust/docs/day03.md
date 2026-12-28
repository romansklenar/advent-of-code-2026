# Day 3: Foggy Forest

Solution: [`src/bin/03.rs`](../src/bin/03.rs) · benchmark: [`benches/day03.rs`](../benches/day03.rs) ·
other languages: [Go](../../go/docs/day03.md), [Swift](../../swift/docs/day03.md),
[Kotlin](../../kotlin/docs/day03.md), [Python](../../python/docs/day03.md),
[Elixir](../../elixir/docs/day03.md), [Elm](../../elm/docs/day03.md),
[Ruby](../../ruby/docs/day03.md), [Rattle](../../rattle/docs/day03.md)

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
the row-pair search (Go and Ruby): parse into a row-major `bool` grid plus the sorted tree columns
of each row (`Forest::parse`); then pair every tree with the trees to its right in the rows up to
`max_down` below it as the distinguished side, and look up the other two corners in the grid
(`Forest::count_squares`), pruned where the square would leave the map. Part one is
`max_down = 0` (pairs within a row), part two `max_down = height`. The work is the number of tree
pairs visited, O(trees²) at worst.

**Contract** (as in the Go and Rattle ports): rows are words separated by any whitespace; all rows
equally long, only `#` and `.`. A ragged row or an unknown cell is malformed and an empty input
has no map: all give `None`. A map without trees has 0 squares.

**Naive twins** (test oracles): every tree with every side length (part one) or every side vector
`(a, b)`, `a >= 1`, `b >= 0` (part two) that keeps the square on the map. O(trees × size) and
O(trees × size²).

## Best variant (`best::part_one_best`, `best::part_two_best`)

The earlier optimised version (`git show 90e72ff:rust/docs/day03.md` for its notes and rejected
attempts): each row as 64-bit masks, parsed eight cells at a time (SWAR). Where it differs from the
reference:

- part one: the same row-pair idea, on bit masks;
- part two: a different algorithm. The map is also stored by columns and by diagonals, so for a
  tree and a row offset `b` the three other corners lie on one row, one column and one diagonal,
  and 64 side lengths `a` are checked at once with `popcount(row & column & diagonal)`;
- wide words, popcount and `u128` shifts are not portable (Ruby would need bignums), which is why
  the reference uses the pair search on a `bool` grid;
- input contract: rows end at `\n` (a trailing `\r` is dropped), so a space inside a row is
  malformed; an empty input is an empty map with `Some(0)` squares (the reference: `None`).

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

`cargo test --bin 03`: the statement's maps for both parts, the full-grid formula, malformed maps,
and generated maps of different shapes and densities (across the 64- and 128-column mask word
boundaries) on which the reference and the best variant must match the naive twins.
