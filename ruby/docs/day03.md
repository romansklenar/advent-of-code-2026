# Day 3: Foggy Forest (Ruby)

Solution: [`lib/advent_of_code/day03.rb`](../lib/advent_of_code/day03.rb) ·
tests: [`test/day03_test.rb`](../test/day03_test.rb) · benchmark: [`bench/day03.rb`](../bench/day03.rb) ·
Rust version: [`rust/docs/day03.md`](../../rust/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a map: a grid of trees (`#`) and open ground (`.`). We look for groups of four trees
that sit exactly on the corners of some square. Part 1: only squares with horizontal and vertical
sides (of any size). Part 2: squares at any rotation (a side is any integer vector, e.g. "2 right,
1 down"). The answer is the number of such squares.

Our input: 141 × 141 cells, 1,332 trees.

## The Ruby solution

### Naive version

Trees as a set of `[row, column]` pairs (`to_set`), read with a parser of its own
(`each_char.with_index`), so that the naive version also checks the parser of the final version.

- `part_one_naive`: every tree as the top-left corner and every side length, three set lookups.
  O(trees × height).
- `part_two_naive`: every **ordered** pair of trees `permutation(2)` as a side; the side vector
  rotated by 90° gives the other two corners. Every square has four sides that we find this way
  (with the square on the same side), hence the result `/ 4`. O(trees²), here 1.77 million pairs.

### Final version: one method for both parts

The key idea (the same as in Rust, but we also arrived at it from the naive version): when we walk
around a square, each side is the previous one rotated by 90°. Written as (right, down) steps, the
four sides are `(r, d)`, `(-d, r)`, `(-r, -d)` and `(d, -r)`, and **exactly one** of them has
`right` ≥ 1 and `down` ≥ 0 (rotating by 90° moves a non-zero vector through the four quadrants,
and that half-open quadrant is one of them). So counting a square only from that side counts it
exactly once. (Since 2026-12-12 the code comment states the proof this way, after the crisp
two-line version in another solver's solution, raul-glezz.) From its start `(row, col)` the other
corners are

```
(row + down, col + right)   (row + right, col - down)   (row + right + down, col + right - down)
```

So it is enough to pair every tree with the trees in the rows below it (or in the same row) that
lie to the right, and to look into the map twice. Every square is found exactly once, with no
division and no set of found squares. Squares aligned with the grid are the case `down = 0`, so
both parts call the same method:

```ruby
def part_one(input) = count_squares(input.split, tilted: false)   # only down = 0
def part_two(input) = count_squares(input.split, tilted: true)    # down = 0..min(col, rest of height)
```

- `tree_columns(row)`: the tree columns in a row (ascending), see the optimisations below.
- `squares_from(...)`: for a tree and a `down`, walks the trees in row `row + down`. They are
  sorted by column, so the first one whose square would fall off the bottom of the map ends the
  search (`break`).
- `tree?(rows, row, col)`: `col >= 0 && row < rows.size && rows[row].getbyte(col) == TREE`, so a
  corner off the map (left, right or below; the search never goes above, since `right ≥ 1`) is
  simply not a tree. Until 2026-12-12 it was only `rows[row].getbyte(col)`
  and relied on its callers: a negative column would have read from the *end* of the row in Ruby
  (a wrong tree), a row below the map would have raised `NoMethodError`. The callers never passed
  either (`max_tilt ≤ col` keeps `col - down ≥ 0`, the `break` keeps the corners' rows on the
  map), but nothing enforced it; now those two checks are only pruning, and correctness of the
  corner lookups does not depend on them. (The other half of the bound, `down ≤ rows.size − 1 − row`,
  is still required: it keeps `trees_by_row[row + down]` on the map.) A column past the end of a
  row returns `nil` from `getbyte` either way. The guard costs about 1–4 % in the main version and
  7–10 % in the fast one (same-run comparison below).
- `input.split` splits on whitespace, so it handles `\r\n` and a trailing newline by itself.

**Complexity:** O(Σ over trees and `down` of the number of trees in row `row + down`). On our input
591,642 passes through the inner loop: 393,925 only skip a tree left of `col`, 23,571 end with
`break` and 174,146 are real candidates. Thanks to the short-circuit `&&` the candidates cost only
186,795 byte reads in total (the second corner is read only if the first one holds a tree). For
part 1 only pairs of trees in the same row. Memory: the rows and the arrays of tree columns,
O(height + trees).

## Optimisations and measurements

Ruby 4.0.10, YJIT, benchmark-ips, real input. **Preliminary numbers from 2026-12-09**: other agents
were working on the machine at the same time (load average ≈ 5); the lead agent will re-measure the
benchmarks sequentially. Mainly the ratios within one run are worth comparing.

| Version | Part 1 | Part 2 | |
|---|---|---|---|
| naive: set of `[r, c]`, all sizes / all pairs | 39.5 ms | 277.8 ms | |
| 1. one side per square + pairs of trees, parser `(0...size).select` | 867 µs | 8.77 ms | |
| 2. **final:** parser via `byteindex` | **435 µs** | **8.41 ms** | 91× and 33× faster than naive |

Why:
- **The main gain is the algorithm.** In part 2 the naive version tries all 1.77 million ordered
  pairs, hashing `[r, c]` arrays (an allocation for every lookup). The final one tries only the
  trees that can be the end of a "canonical" side at all, and reads string bytes.
- **Parser via `byteindex` (part 1 2×).** The profile of the first version showed that in part 1
  finding the trees in the rows took 54 % of the time (`Enumerable#select` over all 141 columns,
  a block for every cell). `byteindex("#", from)` skips the ground in C, and Ruby loops only once
  per tree (the map is ≈ 6.7 % trees). Microbenchmark, all 141 rows:

  | Row parser | Time |
  |---|---|
  | `columns << col while (col = row.byteindex("#", col + 1))` (final) | 68 µs |
  | the same with `index` | 75 µs |
  | `row.size.times.select { getbyte == 35 }` | 459 µs |
  | `(0...row.size).select { getbyte == 35 }` (version 1) | 488 µs |
  | `each_char.with_index.filter_map` | 1.39 ms |

  `byteindex` is also consistent with `getbyte`: both count in bytes.

**Rejected attempts** (part 2 unless stated otherwise; variants measured via `send` are a few per
cent slower, so I compare them with each other):

| Attempt | Time | Why rejected |
|---|---|---|
| `while` loops instead of `sum`/`each` (no blocks) | 5.67 ms (vs. 8.45 ms) | **now `part_one_fast` / `part_two_fast`**, see below; originally rejected: manual indices and counters |
| `tree?` inlined straight into the condition | 8.01 ms (vs. 8.45 ms) | 5 %, not worth losing a named idea |
| find the start in the row with `bsearch_index` instead of skipping | 15.7 ms (vs. 8.0 ms) | calling `bsearch` with a block costs more than skipping a few trees |
| precomputed "trees right of a column" (shared array slices) | 11.1 ms (vs. 8.39 ms) | building 141 × 141 slices costs more than it saves |
| index table "first tree to the right" | 12.6 ms (vs. 8.39 ms) | the same |
| `count { right.between?(...) && ... }` without `break` | 26.0 ms | cannot stop early |
| walk pairs of rows, then pairs of trees | 14.7 ms | more passes, no early exit |
| bit masks as Integer (rows, columns, diagonals; like the final Rust version), popcount via `to_s(2).count("1")` | 11.3 ms | the masks have 141 bits, i.e. bignums: every shift and `&` allocates; also a problem for Spinel |
| part 1: pairs of rows as Integer masks, `popcount(m & (m >> s))` | 980 µs (vs. 867 µs in version 1) | slower than pairs of trees, bignums, and above all it would split an otherwise elegant shared method |

**Fast twins `part_one_fast` / `part_two_fast`.** The user's decision from 2026-12-09: keep both,
the readable optimised version and the fastest one measured. Re-examined on 2026-12-12, see
"Readability pass" below: kept. `count_squares_fast` and
`squares_from_fast` search exactly like `count_squares` and `squares_from` (the same parser
`tree_columns`, the same `tree?`), only instead of `sum`/`each` with blocks they use `while` loops
with manual indices and counters. Measurements (`rake 'bench[3]'`, YJIT, real input; other agents
were running at the same time, load average ≈ 4):

| Part | Naive | Optimised | **Fast** | Fast vs. optimised |
|---|---|---|---|---|
| 1 | 39.2 ms | 425 µs | **185 µs** | 2.3× |
| 2 | 274 ms | 8.18 ms | **4.56 ms** | 1.8× |

In part 1 the gain is bigger than the part 2 attempt suggested: there the inner loop is short
(pairs of trees in one row), so the overhead of the `sum` blocks is a bigger share of the time.

### Readability pass (2026-12-12)

The user decided on 2026-12-12 that readability mostly outweighs speed: a `_fast` twin stays only
for a substantial measured gain, and goes at about 1.2× or less or a gain of a few µs (days 1 and 2
lost theirs). Changes here:

- the comment on `count_squares` now states the proof that each square is counted once as the four
  side vectors `(r, d)`, `(-d, r)`, `(-r, -d)`, `(d, -r)`, exactly one of which has `right ≥ 1`
  and `down ≥ 0`;
- `tree?` is safe for any corner the search can produce (a negative column, a column past the
  row's end, a row below the map: no tree; a row *above* the map cannot occur, since `right ≥ 1`),
  with a direct test
  `test_corners_off_the_map_are_not_trees` (it fails on the old `tree?`: the negative column read
  the tree at the row's end, and the row below the map raised `NoMethodError`);
- the stale "2.3x / 1.8x" in the fast twins' comment updated.

**Decision: the fast twins stay.** Same-run comparison (one process, YJIT, real input, load
average ≈ 8–9, provisional); the New columns have the guarded `tree?`, the Old ones the
unguarded one:

| Part | Old main | New main | Old fast | New fast | Fast vs new main |
|---|---|---|---|---|---|
| 1 | 441 µs | 447 µs | 193 µs | 207 µs | 2.2× (saves ~240 µs) |
| 2 | 8.37 ms | 8.68 ms | 4.71 ms | 5.19 ms | 1.7× (saves ~3.5 ms) |

`rake 'bench[3]'` after the change (load ≈ 14–36): part 1 optimised 449 µs, fast 205 µs (2.19×),
naive 40.5 ms; part 2 9.66 ms, fast 5.07 ms (1.91×), naive 291 ms. Before (load ≈ 12–22): part 1
617 µs, fast 291 µs (2.12×), naive 61.3 ms; part 2 14.2 ms, fast 6.39 ms (2.21×), naive 365 ms.

That is 1.7–2.2× and milliseconds per call in part 2, well above the "≈ 1.2× or a few µs" bar, so
the twins stay; the main version remains the one to read. Also measured and not adopted, to see
whether the readable code could close the gap instead:

| Variant (whole `count_squares`, same run) | Part 1 | Part 2 |
|---|---|---|
| main (nested `sum`) | 441 µs | 8.63 ms |
| outer loops as `each` + `count +=` instead of nested `sum` | 324 µs | 7.89 ms |
| main outer loops + the `while` inner loop of the fast twin | 408 µs | 7.18 ms |
| fast twin | 219 µs | 5.69 ms |

Neither closes the gap (part 1 still 1.5×, part 2 1.3–1.4×), and each would only trade one style
for another, so the nested `sum`s stay.

`lib/advent_of_code/day03.rb`: 135 → 137 lines (the longer proof comment and the guard; nothing
removed). `test/day03_test.rb`: 90 → 99.

Lesson: if you want fast Ruby, let C do the "empty" work (`byteindex` over the ground) and loop in
Ruby only over what actually carries information (the trees). The Rust trick (64 candidates in one
word) does not carry over to Ruby: an Integer with more than 62 bits is a bignum on the heap.

## Tests

`bundle exec rake test TEST=test/day03_test.rb`. Every check except the `tree?` one runs for the
naive, the optimised and the fast version:

- `data/examples/03.txt` (a 3 × 3 grid of trees): part 1 = 5, part 2 = 6 (plus a "diamond" through
  the midpoints of the sides; the puzzle gives no number for part 2, counted by hand);
- all 10 maps from the part 1 puzzle and all 8 maps of part 2 (constants `ALIGNED_EXAMPLES`,
  `ROTATED_EXAMPLES`, maps as `%w[...]` row by row);
- a full n × n grid (n = 1…9): Σ k² (k < n) aligned squares and n²(n² − 1)/12 in total
  (the formula matches the puzzle example 7 × 7 → 196);
- maps without a square, including empty input, a single row, a single column → 0;
- `tree?` directly: a negative column, a column past the row's end and a row below the map are
  not trees;
- `\r\n` and a trailing newline;
- 100 random maps up to 25 × 25 with varying density (`Random.new(2026)`): optimised =
  fast = naive and part 2 ≥ part 1.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt` (the accepted answers).

## Profiling

`bundle exec rake 'profile[3]'` (stackprof, wall clock; I read the top entries from
`tmp/stackprof-03-partP.dump` with `bundle exec stackprof ... --text`):

- **part 1:** `squares_from` 19 %, `Enumerable#sum` 17 %, `Array#each` 14 %,
  `count_squares` 10 %, GC (sweeping + marking) 13 %, `String#byteindex` 6 %, `String#split` 5 %.
  Before the parser change: `Enumerable#select` + `Range#each` + `tree_columns` 54 % together.
- **part 2:** `squares_from` 37 %, `Array#each` 28 %, `Enumerable#sum` 12 %, `tree?` 8 %,
  `Range#each` 4 %; the parser is under 1 %, GC 2 %. The time is in the inner loop itself, which
  only a less readable `while` can speed up further (that is what `part_two_fast` does, see above).

memory_profiler (both parts the same): one run allocates 134 kB in 1,758 objects, retained 0 B.
Roughly: 141 strings from `split` and 141 column arrays (parser), 1,332 ranges `0..max_tilt`
(one per tree), 141 pairs `[trees, row]` from `each_with_index.sum` and a few others. So counting
allocates one small `Range` per tree, but nothing per candidate.

## ActiveSupport

The solution does not use ActiveSupport.

## Spinel

- **No bignums:** all numbers are coordinates (< 141) and square counts (at most on the order of
  trees², here a little over a thousand); nothing comes close to 2⁶³. The rejected variant with Integer masks would,
  on the other hand, need 141-bit numbers.
- The final version uses only `String#split`, `String#byteindex`, `String#getbyte`, arrays,
  ranges, `sum`/`each`/`map`, the keyword argument `tilted:` and endless methods. To check in
  Spinel (unverified, I do not know whether it supports them): an enumerator without a block
  (`each_with_index.sum`), `Range#sum` with a block, and the loop `while (col = row.byteindex(...))`,
  where `col` is alternately an Integer and `nil`.
- Only the naive version uses `Set` (`to_set`, part of the core in Ruby 4), `Array#permutation`
  and destructuring of block parameters `|(row, col), (end_row, end_col)|`; if Spinel could not
  handle them, it would be enough to leave the naive methods out of the AOT build or to replace
  `Set` with a `Hash`.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`docs/benchmarks.md`](../../docs/benchmarks.md), including a comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel without changes, and the binary gives the same answers
as CRuby (on the real input and on the examples). So the concerns in the section above did not
materialise for this code. Measurements of CRuby + YJIT vs. Spinel: [`spinel.md`](spinel.md).

On 2026-12-12, after the readability pass (the guarded `tree?`), the day was compiled again from a
temporary copy of `spinel/day03.rb`: the binary gives CRuby's answers on the real input, the example
and the rotated "diamond" map from the puzzle.
