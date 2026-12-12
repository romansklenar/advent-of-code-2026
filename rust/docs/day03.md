# Day 3: Foggy Forest

Solution: [`src/bin/03.rs`](../src/bin/03.rs) · benchmark: [`benches/day03.rs`](../benches/day03.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Part 1

**Task:** the map is a grid of trees (`#`) and ground (`.`). Count the grid-aligned squares (sides
horizontal and vertical, any size) that have a tree in all four corners. The puzzle has 10 small
examples, e.g. a full 5×5 grid has 16 + 9 + 4 + 1 = `30` squares.

Our input: 141 × 141, 1,332 trees (≈ 6.7 % of the cells), 7,013 pairs of trees within rows in
total.

### Algorithm (final: pairs of trees in a row)

1. **Parsing** (`Forest::parse`) into bit masks: each row = `⌈width/64⌉` `u64` numbers, bit `c` =
   a tree in column `c`.
2. **Counting** (`count_squares_pairs`): two trees in the same row in columns `c1 < c2` are the top
   edge of exactly one possible square with side `s = c2 − c1`. It exists when the row `s` lower
   has a tree in both `c1` and `c2`, which is two bit reads.
3. The tree columns in a row are read directly from the mask: the lowest set bit
   (`trailing_zeros`), then we clear it (`rest & (rest − 1)`). This way we visit only the trees,
   not all the cells.
4. The columns in a row come in ascending order, so as soon as the bottom row would fall off the
   map, the inner loop ends (`break`).

**Complexity:** O(Σ trees_in_row²), i.e. the number of pairs of trees within rows (here 7,013).
Memory: just the bit masks (rows × ⌈width/64⌉ × 8 B) and one reused buffer.

### Optimisations and why

Criterion times (µs) on the real input. The naive version serves only as a reference in the tests
and the benchmark; the first `part_one` used the bitset (step 2), and one cold run of
`cargo solve 3 --release` took 120 µs.

| Step | parse | counting | total | memory (DHAT) | What changed |
|---|---|---|---|---|---|
| 1. naive (`count_squares_naive`) | 21.0 | 67.6 | ≈ 89 (sum) | – | every tree × every side length, 3 corner checks |
| 2. bitset of row pairs (`count_squares`) | 21.0 | 59.6 | 81 | – | `popcount(both & (both >> s))` |
| 3. pairs of trees (`count_squares_pairs`) | 34.8 | 7.5 | 42 | – | a different algorithm + a byte-by-byte parser (slower!) |
| 4. parser by rows and 64-byte blocks | 24.4 | 7.4 | 32 | – | `all` + `fold` over blocks |
| 5. SWAR: 8 cells in one `u64` | 11.3 | 8.0 | 19.4 | 17.7 kB / 20 allocations | a multiplication gathers the bits |
| 6. pre-allocation + counting `#` | 14.4 | 7.4 | 21.8 | 6.6 kB / 3 allocations | fewer allocations, but an extra pass |
| 7. **final:** bit masks only | **9.7** | **8.9** | **18.7** | **4.5 kB / 2 allocations** | tree columns are read from the masks |

Why, and what we learnt:
- **The bitset (step 2) hardly helped.** It processes 64 columns at once, but goes through *all*
  ~9,900 row pairs (top, bottom). The naive version skips empty cells, and the map is sparse.
  A better algorithm beats micro-optimisation.
- **Pairs of trees (step 3) are 9× faster** at counting: the work is proportional to the number of
  tree pairs (7,013), not to the size of the map.
- **The byte-by-byte parser (step 3) was slower** than `lines()`: several conditions on every byte
  (start of line, length, kind of character) and an index with a multiplication.
- **By rows and blocks (step 4):** the character check (`all(...)`) and building the mask (`fold`)
  for a whole row at once. In step 5 the check changed to `filter(...).count()` (no early exit).
  We assume the compiler turns such branch-free loops into SIMD instructions; however, we did
  **not check** the generated machine code, so this is a hypothesis, not a verified fact.
- **SWAR (step 5)**, i.e. "SIMD within a register": `#` = 0x23 and `.` = 0x2E differ in the lowest
  bit. We load 8 bytes as one `u64`, keep only the lowest bits with the mask `0x0101…01`, and
  multiplying by the constant `0x0102_0408_1020_4080` gathers those 8 bits in the top byte of the
  product. One multiplication instead of eight shifts. We verified the trick beforehand in Python
  on random data, and in Rust it is guarded by the test `test_row_mask_matches_cell_by_cell`.
- **Pre-allocation (step 6):** DHAT showed 20 allocations, because vectors reallocate as they grow.
  Counting `#` in advance reduced them to 3, but the extra pass itself cost more (+3 µs) than the
  reallocations saved. Fewer allocations ≠ automatically faster; always measure.
- **Final step 7:** do not store the list of tree columns at all and read it from the masks into
  one reused buffer. The parser does less work (9.7 µs) and memory dropped to 2 allocations.
  Counting is ~1.5 µs slower (the columns are extracted on every pass), but overall it is the best
  version.
- **`as_chunks::<8>()`** (instead of `chunks_exact(8)`, recommended by `clippy`) returns fixed-size
  `[u8; 8]` arrays, so `u64::from_le_bytes` needs neither `try_into().unwrap()` nor a bounds check.

### Tests

`cargo test --bin 03`:
- `test_part_one`: an example with 5 squares (`data/examples/03.txt`);
- `test_part_one_all_examples`: all 10 maps from the puzzle, for all three algorithms;
- `test_bitset_matches_naive_across_word_boundaries`: a 130 × 130 map, squares across 64-bit word
  boundaries; all three algorithms must agree with the naive version;
- `test_row_mask_matches_cell_by_cell`: the SWAR trick vs. a plain computation for various lengths;
- `test_parse_rejects_bad_maps`: rows of unequal length, an unknown character, empty input, `\r\n`.

### Benchmark and profiling

- `cargo bench --bench day03`: measures `parse`, all three counting algorithms and the whole
  `part_one`. Before measuring it checks that the algorithms agree on the real input.
- `cargo solve 3 --dhat`: 4,536 B in 2 allocations, 0 B at the end: bit masks
  142 × 3 × 8 B = 3,408 B (the row count estimate is one higher) + the column buffer 141 × 8 B = 1,128 B. Report: `dhat-heap-03-part1.json`.

### Result

On our input: the accepted number of squares, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Sequential re-measurement

On 2026-12-08 we ran all benchmarks (`cargo bench --bench dayNN`, days 1–8) sequentially, one
after another (load average ≈ 2.5–4.5). Criterion median:

| Measurement | Time |
|---|---|
| `Forest::parse` | 9.43 µs |
| `count_squares_naive` | 73.4 µs |
| `count_squares` (bitset) | 59.4 µs |
| `count_squares_pairs` | 7.83 µs |
| `part_one` | **17.38 µs** |

The conclusions from the tables above hold; the absolute numbers differ only by a few percent.

### After simplification (2026-12-08)

All eight benchmarks again, sequentially, one after another, with nothing else running (load
average ≈ 2.8–3.6), this time **after simplifying the code** (see "Simplification" at the end).
Both parts, criterion median; the table above stays as history.

| Measurement | Time |
|---|---|
| `Forest::parse` | 9.65 µs |
| `count_squares_naive` / bitset / `pairs` | 60.9 / 63.2 / 8.87 µs |
| `part_one` | **18.84 µs** |
| `count_rotated_naive` / `pairs` / `masks` | 3,285 / 733 / 302 µs |
| `part_two` | **312.9 µs** |

## Part 2

**Task:** the same map, but now squares in *any rotation* count: it is enough for four trees to
form the vertices of a square; the sides do not have to be horizontal and vertical. The vertices
lie in cells, so a side is an integer vector, e.g. "2 right, 1 down". The puzzle has 8 examples,
among them a full 7 × 7 grid with `196` squares.

### Key idea: count every square exactly once

We walk around the sides of a square as four vectors, each being the previous one rotated by 90°.
Of these, **exactly one** has the form `(a, b)` = "`a` columns right, `b` rows down" with `a ≥ 1`
and `b ≥ 0` (a 90° rotation moves the vector into the next quadrant). For a tree `p` = (row `r`,
column `c`) and such a vector, the other corners are:

- `(r + b, c + a)`: the end of the side,
- `(r + a, c − b)`: the end of the perpendicular side (the vector rotated by 90°: `(−b, a)`),
- `(r + a + b, c + a − b)`: the opposite corner.

So if for every tree we try every `(a, b)` with `a ≥ 1`, `b ≥ 0`, we find every square exactly once
(from its "top-left" corner), without dividing the result and without a set of squares already
found. Grid-aligned squares are the case `b = 0`, which is why part 2 ≥ part 1.

Map bounds: `b ≤ c` (left corner), `a + b < height − r` (bottom corner), `a < width − c` (right
corner).

### Algorithms

1. **Naive (`count_rotated_naive`):** every tree × every `(a, b)` within bounds × 3 bit reads.
   O(trees × size²); on our input ≈ 2.4 million checks.
2. **Pairs of trees (`count_rotated_pairs`):** for a tree `p` and an offset `b` the candidates are
   not all values of `a`, only the trees in row `r + b` to the right of `c`. We read them from the
   row's bit mask with the same trick as in part 1 (`trailing_zeros`, `rest & (rest − 1)`); the
   columns increase, so as soon as the square would fall off the map we stop (`break 'words`, a
   labelled `break` ends the outer loop). Each candidate then needs two bit reads. On the input
   174,146 candidates (instead of 2.4 million).
3. **Three views of the map (`count_rotated_masks`, final):** for a fixed `p` and `b`, as `a`
   grows, the other three corners move along lines:
   - `(r + b, c + a)` along **row** `r + b`,
   - `(r + a, c − b)` down along **column** `c − b`,
   - `(r + a + b, c + a − b)` along a **diagonal** (the difference row − column is the same for all
     `a`, `r − c + 2b`).

   So we store the map three times as bit strings: by rows (we already have that), by columns
   (bit = row) and by "↘" diagonals (bit = row). From each we take 64 bits starting at the right
   place (the function `window`, a shift across the boundary of two `u64`s), compute
   `row & column & diagonal`, and `count_ones()` directly counts the squares for 64 values of `a`
   at once. Finally a mask cuts off the values of `a` that would fall off the map. On the input
   65,671 (tree, `b`) pairs and 76,174 loop iterations, each reading 3 windows (without branching
   on individual candidates).

**Complexity of the final version:** O(trees × height × ⌈size / 64⌉) plus a one-off construction
of the column and diagonal masks, O(trees). Memory: 3 sets of bit masks, each ≈ (number of lines) ×
⌈height / 64⌉ × 8 B.

### Optimisations and measurements

Criterion, real input, **one run for all versions** (`cargo bench --bench day03`), median.
Caution: measured while 7 other agents were working on the machine in parallel (load average
14–25), so the absolute numbers are very noisy; only ratios within one run are meaningful.
A second (earlier) run for comparison is in the 4th column; it took place before the loop in
`count_rotated_pairs` was changed because of `clippy` (a labelled `break`, the same algorithm).

| Step | counting | `part_two` total | 2nd run (counting) | What changed |
|---|---|---|---|---|
| 1. naive (`count_rotated_naive`) | 4.03 ms | – | 7.45 ms | tree × every `(a, b)` × 3 checks |
| 2. pairs of trees (`count_rotated_pairs`) | 1.18 ms | – | 0.79 ms | candidates only from trees in the row |
| 3. **final:** three masks (`count_rotated_masks`) | **0.70 ms** | **0.95 ms** | **0.43 ms** | 64 values of `a` with one AND + popcount |

`cargo time 3` (under the same load): part 2 **534 µs**, part 1 25 µs. `part_two` also includes
`Forest::parse` (≈ 10 µs); so the difference 0.70 vs. 0.95 ms is probably mostly noise
(hypothesis).

Why, and what we learnt:
- **The naive version is slow because the vector has two dimensions.** In part 1 a square had one
  side length; here it is `(a, b)`, so there are on average ~1,800 vectors per tree instead of ~49
  side lengths.
- **Pairs of trees (3–9× faster, depending on the run):** the work is proportional to the number of
  trees that come into question (174 thousand), not to the number of vectors (2.4 million). But
  each candidate still means two random bit reads and many poorly predictable branches (tree
  yes/no).
- **Three masks (another ~1.7–1.8× in both runs):** they do the same work 64 at a time with bitwise
  operations, without data-dependent branches. The cost: two more copies of the map (columns,
  diagonals) and assembling windows across word boundaries. That removing the branches is what
  matters is a **hypothesis** (we did not measure CPU counters, e.g. with `perf`/Instruments).

**Rejected / untried ideas:**
- *Pairs of trees as the main solution:* correct and simpler, but slower than the masks in the same
  run; kept as a `pub fn` for the tests and the benchmark (like `count_squares` in part 1).
- *Whole rows for each vector `(a, b)`* (an extension of the part 1 bitset: `row(r) & shift(row(r + b), a)
  & …` for all `r`): ≈ 10,000 vectors × ~70 rows × 3 words × 3 shifts, an estimated several
  million operations. We did not try it, because already in part 1 the bitset lost to an algorithm
  that visits only the trees (an estimate, not a measurement).
- *A set of points (`HashSet`) and all pairs of trees as a diagonal or a side:* O(trees²)
  ≈ 890 thousand pairs with hashing. We used this only as an independent check in Python, not in
  Rust.

### Verifying the result

- The naive, pair and mask versions give the same number on the real input (the benchmark checks
  this with `assert_eq!` before measuring).
- An independent Python script (outside the repository) with a **different algorithm**: every pair
  of trees as a *diagonal*; from the midpoint and half the diagonal rotated by 90° it computes the
  other two corners and looks them up in a set; every square has 2 diagonals, hence result / 2. It
  also gives the accepted answer and matches the examples from the puzzle (6, 6, 5, 196, 1).

### Tests

`cargo test --bin 03` (part 2):
- `test_part_two`: the example `data/examples/03.txt` (a 3 × 3 grid of trees): 4 small + 1 large
  aligned square + 1 rotated one (a "diamond" through the midpoints of the sides) = `6`, counted by
  hand (the puzzle does not give a part 2 number for this map);
- `test_part_two_all_examples`: all 8 maps from the part 2 puzzle, naive, pair and mask versions;
- `test_part_two_full_grid_formula`: a full n × n map has n²(n² − 1) / 12 squares (the formula
  matches the example from the puzzle: 7 × 7 → 196), verified for n = 1…12;
- `test_part_two_fast_versions_match_naive_on_generated_maps`: generated rectangular maps
  (tall and wide, over 64 and 128 columns, a single row, a single column, and 135 × 130 with
  squares with `a ≥ 65`, which need the second 64-bit window); all versions = naive and part 2 ≥
  part 1; empty input → `0`, invalid character → `None`.

The examples are in the code as the constant `EXAMPLES_PART_TWO` (like `EXAMPLES` from part 1),
not in files `data/examples/03-2.txt`.

### Profiling (DHAT)

`cargo solve 3 --dhat` → `dhat-heap-03-part2.json`: **14,664 B in 4 allocations**, 0 B at the end:

| Allocation | Size |
|---|---|
| row bit masks (`Forest::parse`, estimate of 142 rows × 3 words × 8 B) | 3,408 B |
| column masks (141 × 3 × 8 B) | 3,384 B |
| diagonal masks (281 × 3 × 8 B) | 6,744 B |
| buffer with the tree columns of a row (141 × 8 B) | 1,128 B |

Compared to part 1 (4,536 B, 2 allocations) only two extra copies of the map were added.

### Open questions

- For every (tree, `b`) pair the mask version builds up to 3 windows even where row `r + b` to the
  right of the tree is empty; skipping empty rows could save some of the work (not measured).
- The numbers come from a loaded machine; the lead agent will re-measure the benchmarks
  sequentially.

### Result

On our input: the accepted number of squares, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Simplification (2026-12-08)

Code clean-up without changing the answers (`tests/answers.rs`: 16/16). Criterion against a baseline
saved the same day (median, µs, nothing else running).

- `count_squares` (bitset) uses `window()` instead of its own two-word shift; the `height()` getter
  was removed. `count_squares` 60.2 → 62.1 (+3 %, a variant only for comparison, not `part_one`);
  `part_one` 18.65 → 17.62 (noise between runs).
- `count_rotated_masks`, three attempts measured separately:
  1. **accepted:** compute the row window first and `continue` on zero (no tree in that stretch
     of the row → nothing to check): 352.1 → 344.4 (−3 %);
  2. **rejected:** collect the tree positions once instead of two passes of `trees_in_row`:
     344.4 → 345.2 (no gain, plus an allocation);
  3. **accepted:** one extra zero word at the end of every column and diagonal, and the window
     `padded_window` as a single 128-bit shift (`u128` from two words `>> start % 64`) without
     `get().unwrap_or(0)` and without a branch: 344.4 → 300.0 (−13 %). The rows still need the
     window without padding (`window`) (the bits beyond the row width are cut off by the mask).
  In total `part_two` 362.8 → 309.7 µs (−14.7 %).
