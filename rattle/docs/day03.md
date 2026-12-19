# Day 3: Foggy Forest (Rattle)

Solution: [`day03/src/main.rt`](../day03/src/main.rt) · other languages:
[Rust](../../rust/docs/day03.md), [Ruby](../../ruby/docs/day03.md), [Go](../../go/docs/day03.md)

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

Walking round a square, its sides as (right, down) steps are `(r, d)`, `(-d, r)`, `(-r, -d)` and
`(d, -r)`, each the previous one turned by 90°. Exactly one of them has `right >= 1` and
`down >= 0`, so a square counted only from that side is counted once, without dividing. From the
side's first corner `(row, col)` the other corners are `(row + down, col + right)`,
`(row + right, col - down)` and `(row + right + down, col + right - down)`.

So every tree is paired with the trees to its right in the rows at or below it, and the other two
corners are looked up in the grid. Only pairs whose square stays on the map are tried (the Go and
Ruby ports' pruned search):

- `down` runs from 0 to `min(col, height - 1 - row)`: more would put a corner left of the map or
  below it;
- in row `row + down` the trees come in column order, so the first one with
  `row + right + down >= height` ends the row (its square would leave the map at the bottom).

Inside these bounds every corner is on the map, so the lookups need no bounds check (an index out
of range would still panic in the dialect). Part one is the same search with `down = 0` only: two
trees in a row, `s` apart, with trees in the same columns `s` rows lower. A test checks both parts
against the plain all-pairs count (every ordered pair of trees, divided by four) on 300
pseudo-random maps. The count is below t² for t trees, so it needs no overflow check, and
`Error::Unsupported` is never built. Part one is O(Σ k²) over rows of k trees; part two O(t²) in
the worst case, far fewer pairs in practice.

**Changed for the same-algorithm benchmark** ([`docs/algorithms.md`](../../docs/algorithms.md)):
the first version tried every ordered pair of trees in the whole map, with a bounds-checked lookup
(O(t²) in both parts), which made it the slowest port by far on this day. The per-row lists and
the pruned search are the reference every port implements; the Rust port's bit masks are faster
but need wide words and popcount. The first version also trimmed the input and each line instead
of splitting at whitespace, so a blank line inside the map was a ragged row there.

| Version | Run time (`scripts/local.sh`, three runs) |
|---|---|
| all pairs of trees | 25–26 ms |
| per-row columns, pruned search | 20–22 ms |

Whole-process times on the real input from `scripts/local.sh` (the Rattle compiler without
proofs, x86-64 Docker under Rosetta), load average about 4.4 with other
sessions running; a day that does almost nothing takes about 20 ms there, so the new version is at
that floor.

**Best variant:** best = reference, no `best.rt`. All pairs of trees took 2.3 ms (part one) and
2.9 ms (part two) per call against 43 µs and 0.98 ms (warm `--bench`, unproved build without
`-O3` under Rosetta, 2026-12-19, load about 3.5).

## Rattle notes

- `usize` coordinates throughout (the bounds keep every corner on the map, so nothing goes
  negative), a `Vec<bool>` and a `Vec<Vec<usize>>`, `split_whitespace`, `bytes`, `enumerate`; a
  small `struct` with one method.
- The tests write the 7 × 7 full map out as a literal rather than use `str::repeat`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the all-pairs version got a verdict,
  so Rattle proved it safe (no undefined behaviour) with no contract and no proof by hand. The
  pruned version builds with the Rattle compiler without proofs (`scripts/local.sh`), its tests
  pass there and both answers match `data/answers.txt`; the proved build (`scripts/check.sh`, 2026-12-19) gives a verdict, its tests pass under `rattle_test`, and every answer matches.
- Run time on the real input with the all-pairs version: 10 ms for the whole process, one run on a
  32-vCPU x86-64 cloud VM; provisional, not a benchmark.
