# Day 6: Obscured Airfield

Solution: [`src/bin/06.rs`](../src/bin/06.rs) · benchmark: [`benches/day06.rs`](../benches/day06.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Part 1

**Task:** the airfield lights form a square grid and each light is wired to its neighbours
horizontally and vertically (not diagonally). The input is tangled: each line says "light `A` is
wired to lights `B, C, …`" (the list may be empty), a wire works in both directions, and neither
the order of the lines nor the light numbers reveal anything. Find the ID of the light exactly in
the middle of the grid.
Example from the puzzle: 3 × 3 lights, the middle one is light `6`.

Our input (checked with a script): 1,569 lines, 1,681 lights (a 41 × 41 grid), 3,280 wires =
exactly 2 · 41 · 40, so **each wire is listed in the input only once** (from one side). The IDs
**are not contiguous**: 1,681 distinct numbers in the range 1..=2026. 112 lights have no line of
their own; they appear only in the lists of other lights.

### Algorithm (final: diagonal walk)

1. **Parsing** (`Grid::parse`) byte by byte: a number is read in one tight loop
   (`read_number`), then a `-` is expected, followed by a comma-separated list of numbers. Each ID
   gets a node number 0..n via `DenseIndex` (a plain `Vec` where `index[id]` = node).
2. **Neighbours** are a fixed array `[u32; 4]` + the number of wires (`degree`) in one flat `Vec`:
   in a grid a light has at most 4 wires. A fifth wire means "this is not a grid" → `None`.
3. **Checks:** the number of lights must be `n²` for odd `n ≥ 3`, and exactly 4 lights have 2
   wires (the corners).
4. **Diagonal walk** (`middle`): from corner `(0,0)` to `(1,1)`, `(2,2)`, … One step
   (`diagonal_step`): from light `here`, which we reached from the previous light on the diagonal
   `prev`, exactly two neighbours lead "forward": those that are *not* neighbours of `prev`. Apart
   from `here`, these two have exactly one common neighbour, and that is the next light on the
   diagonal. In the corner (no `prev`) both neighbours are forward.
5. After `(n − 1) / 2` steps we stand in the middle. We still finish the walk up to `n − 1` steps
   and check that it ended in the opposite corner. This rejects a rectangle that happens to have
   `n²` lights (e.g. 3 × 27 = 81 = 9²): there the walk hits the edge earlier and a step fails.

**Complexity:** parsing O(input length), corner check O(number of lights), walk O(n) steps of at
most 4 × 4 comparisons. Memory: O(number of lights), 4 allocations.

Naive version (`part_one_naive`, `Lights::parse` + `middle_naive`): `lines()` + `str::parse`, a
`HashMap` from ID to node, `Vec<Vec<usize>>` as adjacency lists, BFS from all four corners and
then a search for the light that is equally far from all corners. O(number of lights + wires) per
BFS, 4 BFS in total.

### Optimisations and why

Criterion times (µs) on the real input, **measured under load** (4 other agents ran in parallel,
load average ≈ 7–9). Absolute numbers therefore vary by up to ±20 % between runs; only rows from
the same run are worth comparing. The intermediate steps come from one shared run with all
variants (temporary functions, deleted after measuring), the final row from the last run.
According to the lead agent, the first cold `cargo solve 6 --release` of the naive version took
~0.5 ms (we did not measure it ourselves).

**Parsing:**

| Step | parse | What changed |
|---|---|---|
| 1. naive (`Lights::parse`) | 239 | `lines()`, `str::parse`, `HashMap`, `Vec<Vec<usize>>`, `contains` against duplicates |
| 2. byte-by-byte state machine + `HashMap` + `[u32; 4]` | 205 | only a different parser and flat adjacency |
| 3. + `DenseIndex` instead of `HashMap` | 78 | ID → node with a single read from a `Vec` |
| 4. cursor parser (`read_number`) + preallocation | 50 | one tight loop per number instead of a `match` on every byte |
| 5. **final:** no check for duplicate wires | **40** (46 in the last run) | `connect` just writes both directions |
| for comparison: only read all numbers | 22 | lower bound of the parser (`tokenize_only`) |

**Finding the middle (graph already parsed):**

| Variant | time | What it does |
|---|---|---|
| `middle_naive` (`Vec<Vec>`) | 47 | 4 × BFS with `VecDeque` |
| 4 × BFS on flat `[u32; 4]` | 28 | same algorithm, better data structure |
| 2 × BFS from two corners on the same side | 15 | see below |
| **`middle`: diagonal walk** | **1.1–1.5** | O(n) steps instead of O(n²) |

**Total (last run):** `part_one_naive` 309 µs → `part_one` **48 µs** (≈ 6.4×).

Why, and what we learnt:
- **`HashMap` was the main brake.** Replacing `HashMap` with a `Vec` indexed by ID alone saved
  ~125 µs of 205 (step 2 → 3). Likely cause (hypothesis, not measured separately): Rust's standard
  `HashMap` uses the SipHash hash function, which resists attacks but is slow on short keys; on
  top of that comes the table lookup. Here
  the IDs are small numbers (max. 2026), so `index[id]` is enough. For generality: for an ID above
  `DENSE_LIMIT` (2²⁰) the parser throws away the partial result and starts again with a `HashMap`
  (a test checks this with IDs ≥ 2⁴⁰). We did not try a faster hash (e.g. FxHash); it would have
  needed a new dependency.
- **Flat adjacency** `[u32; 4]` instead of `Vec<Vec<usize>>`: no allocation per light (the naive
  version makes 1,681 of them, see DHAT), the neighbours lie next to each other in memory and
  `u32` is half the size. For BFS this gave 47 → 28 µs; that variant, however, also changed the
  queue (`Vec` with an index instead of `VecDeque`) and the distances (`u32` instead of `usize`),
  so we do not know the share of each change. In parsing (step 1 → 2) the saving was "hidden" by
  the time spent in `HashMap`.
- **Cursor parser (step 4):** the state machine (`match` on every byte, `Option<u64>` for the
  number in progress, end of line and comma merged) was ~28 µs slower. The cursor version has one
  short loop `while digit <= 9` per number and decides about the line structure only once per
  number; that this is the reason for the speed-up is a hypothesis (we did not inspect the machine
  code). The lower bound (only reading numbers) is 22 µs, so building the graph costs ~20 µs.
- **No duplicate check (step 5):** ~20 % faster (50 → 40 µs; in two repeated runs 38–40 vs.
  48–52 µs). An attempt to speed up the check by comparing the whole fixed array
  (`neighbours[a].contains(&b)`, without a variable-length slice) did not help measurably. Why the
  check costs so much (a conditional branch, dependency on the loaded length?) we **did not
  verify**; it is a hypothesis. The input lists each wire once, so the check is unnecessary.
  Consequence: a wire listed twice increases the wire count; in the middle of the grid this gives
  5 wires → `None` (test `test_part_one_repeated_wire`); the naive version skips it. That a
  duplicate wire never leads to a *wrong* answer (only to `None` or to the correct one) we thought
  through for the diagonal (inner lights would have 5 wires), but **did not verify** for all
  cases.
- **2 × BFS instead of 4:** the lights at distance `n − 1` from a corner lie on one diagonal.
  Careful, **two opposite corners are not enough**: from both it is the same diagonal (in the
  3 × 3 example there are three candidates). Two corners on the same side give two different
  diagonals, which cross exactly in the middle. Half the work → half the time (28 → 15 µs).
- **The diagonal walk** is a different algorithm: instead of searching all 1,681 lights it takes
  only 40 steps. Of the remaining ~1 µs, most is the pass over all lights for the corner check
  (hypothesis, not measured separately). Finding the middle is now negligible and all the time is
  in the parser.

Rejected:
- **Byte-by-byte state machine** (step 2/3): replaced by the cursor parser (step 4).
- **Overflow check** (`checked_mul`/`checked_add` → `wrapping_*` + a limit of 19 digits):
  48.2 vs. 50.0 µs, within noise, so the safe variant with the check stayed.
- **Preallocation:** 50.0 (with it) vs. 54.6 µs (without it), in another run the other way round,
  59.7 vs. 52.8 µs: it does not help measurably. We kept it for the smaller number of allocations
  (4 instead of ~40; we did not measure the count without preallocation in DHAT, it is an estimate
  based on capacity doubling).
- **4 × BFS and 2 × BFS on the flat graph**: beaten by the diagonal walk.

Not tried: using the ID directly as the node number (no renumbering, an array of size max. ID +
1), merging `neighbours` and `degree` into one structure, a faster hash. The estimated saving is
at most a few µs out of ~45; the parser is already only 2× above the lower bound of just reading
the numbers.

### Differences in behaviour between the naive and fast versions

On a valid odd square grid they agree (tests). They differ on invalid inputs:
- **odd rectangle** (3 × 5, 3 × 27): the naive version finds the middle of the rectangle (it is
  equally far from all corners), the fast one returns `None`;
- **a wire listed twice:** the naive version skips it, the fast one counts it (typically →
  `None`);
- **spaces around IDs:** the naive version trims them (`trim`), the fast one returns `None`; both
  handle `\r\n`.

### Tests

`cargo test --bin 06` (8 tests for part 1; 13 in total with part 2, see below):
- `test_part_one`: the 3 × 3 example → `6`;
- `test_part_one_5x5`: a hand-built 5 × 5 grid → `13`;
- `test_part_one_matches_naive_on_generated_grids`: generated grids 3, 5, 7, 9, 15, 41 (random IDs
  with gaps and in random order, each wire once from a random side, lines shuffled); always with
  small IDs (`DenseIndex`) as well as IDs ≥ 2²⁰ and ≥ 2⁴⁰ (the `HashMap` fallback). Both versions
  must return the light that the generator knows is in the middle. Randomness comes from a small
  deterministic xorshift (the project has no `rand` dependency);
- `test_part_one_rejects_even_grid`, `test_part_one_rejects_even_and_non_square_grids`:
  2 × 2, 4 × 4, 6 × 6, 1 × 9 → `None` for both versions; 5 × 3 and 27 × 3 → fast `None`, naive
  the middle;
- `test_part_one_rejects_malformed_input`: empty input, a lone light, two dashes, missing dash,
  non-numeric ID, ID outside `u64`, a wire to itself, five wires;
- `test_part_one_line_endings_and_empty_items`: `\r\n`, empty lines, an empty item `9,,8`;
- `test_part_one_repeated_wire`: the documented difference for a duplicate wire.

### Benchmark and profiling

- `cargo bench --bench day06`: measures `parse_naive`, `parse`, `middle_naive`, `middle`,
  `part_one_naive`, `part_one`. Before measuring it checks that both versions give the same
  result.
- `cargo time 6`: ~56 µs (under load); `cargo solve 6 --release`: ~100 µs (a single cold run).
- `cargo solve 6 --dhat` (report `dhat-heap-06-part1.json`):

| Version | total | allocations | peak |
|---|---|---|---|
| naive | 312,300 B | 1,741 | 173,760 B in 1,690 blocks |
| final | **57,948 B** | **4** | 57,948 B |

  - **Naive:** 1,681 allocations are the adjacency lists, one `Vec<usize>` per light. The first
    push allocates a capacity of 4 × 8 B = 32 B, and there are never more than 4 neighbours, so
    they do not grow (1,681 × 32 B = 53,792 B). The remaining 60 allocations: gradual growth of the
    `HashMap` and of the vectors `ids` and `neighbours`, 4 distance arrays from BFS (each
    1,681 × 8 B = 13,448 B) and the `VecDeque` queues. We did not break down the remaining 60 in
    detail in the report.
  - **Final:** exactly 4 preallocated vectors based on the estimate 21,064 B / 12 + 1 = 1,756
    lights: `ids` 1,756 × 8 B = 14,048 B, `neighbours` 1,756 × 16 B = 28,096 B, `degree` 1,756 B
    and `DenseIndex` 3,512 × 4 B = 14,048 B, sum 57,948 B. Nothing else is allocated, not even
    during the walk.

### Open questions

- Why did the duplicate check cost ~10 µs (step 5)? It would need a look at the generated machine
  code or profiling (`cargo instruments`, `samply`).
- The numbers come from a busy machine; the lead agent will rerun the benchmarks sequentially
  later.

### Result

On our input: the accepted light, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Sequential re-measurement

The tables above were produced under load (five agents measured concurrently). On 2026-12-08 we
reran all benchmarks (`cargo bench --bench dayNN`, days 1–8) sequentially, one after another
(load average ≈ 2.5–4.5). Criterion median:

| Measurement | Time |
|---|---|
| `part_one_naive` | 278 µs |
| `part_one` | **44.1 µs** |
| parse: naive / final | 225.5 / 43.2 µs |
| finding the middle: naive / final | 47.1 µs / 0.96 µs |

The conclusions from the tables above hold; the absolute numbers differ only by a few percent.

### After simplification (2026-12-08)

All eight benchmarks again, sequentially, one after another, with nothing else running (load
average ≈ 2.8–3.6), this time **after simplifying the code** (see "Simplification" at the end).
Both parts, criterion median; the table above stays as history.

| Measurement | Time |
|---|---|
| `part_one_naive` / `part_one` | 276.3 µs / **41.97 µs** |
| parse: naive / final | 228.2 / 40.9 µs |
| `part_two_naive` / `part_two` | 255.9 µs / **54.65 µs** |
| `locate_naive` / `unfold` / `locate` | 29.0 / 13.65 / 13.89 µs |

## Part 2

**Task:** the grid has to be oriented correctly. Neighbouring lights are equally far apart and the
wires form little squares, but we may rotate and flip the grid freely. The puzzle states the (x,
y) coordinates where lights `1`, `2` and `3` (the so-called anchors) must end up; this fixes the
orientation and the offset. Question: at which coordinates does light `2026` then lie? The answer
is a pair of numbers in the form `x,y`, so `part_two` returns `Option<String>`.
Example from the puzzle: the same 3 × 3 grid as in part 1, with different (small) anchor
coordinates; light `7` ends up at `12,22`. This example lives directly in the test (the anchors
as a constant in the test); no new file in `data/examples/` was needed.

All four IDs (`1`, `2`, `3`, `2026`) exist in our input.

### Algorithm (final)

The task has two halves:

1. **Unfold the grid** (graph → column/row coordinates of each light). The unfolding is unique
   only up to one of 8 orientations (4 rotations × flip); we pick any one.
2. **Find the orientation and offset** that map the anchor coordinates in our unfolding to the
   coordinates from the puzzle, and apply them to light `2026`.

**Unfolding (`Grid::unfold`), row by row from a corner:**
- Rows 0 and 1 are built together, column by column (a "zip"): the corner and its two neighbours
  start row 0 and row 1. The light below `top[x]` is the only not-yet-placed common neighbour of
  `top[x]` and `bottom[x − 1]`; the next light of row 0 is the only unplaced neighbour of
  `top[x]`. Row 0 ends with a light that has no unplaced neighbour left → the width.
- Why not build the whole of row 0 along the edge first? An edge light has 3 wires and an inner
  one 4, but in a grid of height 2 all lights are edge lights and the wire count does not tell
  where to continue. The zip does not have this problem.
- Every further row: the light below the light above it is its only unplaced neighbour.
- **Check:** all lights are placed, and each has a wire to its left and upper neighbour and
  exactly as many wires as its position in the rectangle allows (4 minus the number of edges).
  Then the wires are exactly the grid's wires (all grid wires exist and there cannot be more), so
  the unfolding is correct no matter what was picked "first" in the earlier steps. This works for
  any rectangle of at least 2 × 2, not just an odd square.

**Orientation (`transform`) by direct computation:** the coordinate differences `d₁, d₂` (from
anchor 1 to anchors 2 and 3 in our unfolding) and `t₁, t₂` (the same in the puzzle) must satisfy
`M · d = t`, where `M` is a 2 × 2 matrix. So `M = T · D⁻¹ = T · adj(D) / det(D)` (computed with
integers in `i128`; the division must be exact). The resulting `M` must be one of the 8
orientations: entries 0 or ±1, columns of length 1 and perpendicular to each other. Otherwise
`None`. Then `position = anchor₁ + M · (light − anchor₁)`.

**Scope decision:** the puzzle only talks about rotation and flipping, so we allow only the 8
orientations (scale 1, no skewed rotation). On our input `M = −I` (rotation by 180°); an
independent Python script (see below) solves a general linear map and got the same. Both versions
reject (`None`) anchors that lie on one line in the grid: the orientation then need not be unique
(a flip along that line does not change the anchors). The anchors from the puzzle do not lie on
one line, so this does not affect us.

**Complexity:** parsing O(input length) (same as in part 1), unfolding O(number of lights) × at
most 4 wires, looking up 4 IDs O(1) (since 2026-12-08 via the ID → node index that `Grid` keeps
from parsing; before that one O(number of lights) pass), orientation O(1).
Memory: O(number of lights), 8 allocations (see DHAT).

**Naive version** (`part_two_naive` = `Lights::parse` + `locate_naive`): coordinates from **two
BFS**: from corner `c` and from the nearest other corner `c₂` (on the same side, `L` wires away).
For a light in column `x` and row `y` the distance from `c` is `x + y` and from `c₂` it is
`L − x + y`, so `x = (d₁ − d₂ + L) / 2`, `y = (d₁ + d₂ − L) / 2`. It finds the orientation by
**trying all 8 matrices**: anchor 1 fixes the offset, anchors 2 and 3 must match, and exactly one
matrix must match. ID → node is a linear search (`position`). Both halves thus differ from the
final version, so the "naive == final" test guards both the unfolding and the orientation
computation.

### Verifying the answer

- `cargo solve 6 --release`: the accepted answer; the naive and final versions give the same on the real
  input (the benchmark checks this with an `assert` before measuring, both
  `locate_naive == locate` and `part_two_naive == part_two`).
- **Independent script** in Python (run with `python3 -I`, kept only outside the repository): its
  own parser, row-by-row unfolding with an edge walk by wire count (works for grids taller than
  2), and a general linear map using fractions (`fractions.Fraction`) without the restriction to
  8 orientations. Result: `M = [[−1, 0], [0, −1]]`, and light `2026` lands where the solution puts it (see `data/answers.txt`); on
  the example `(12, 22)`. That the general map came out as exactly one of the 8 orientations is a
  good sign that the unfolding is correct (a wrong unfolding would give some "skewed" matrix).

### Optimisations and why

Criterion times (µs, median), **measured under heavy load** (7 other agents in parallel, load
average 12–17). Absolute numbers vary by tens of percent; only rows from the same run can be
compared. For `locate*` and `unfold` the graph is already parsed (parsing is the same as in
part 1).

| Measurement | run 1 | run 2 (after preallocation in `unfold`) |
|---|---|---|
| `locate_naive` (2 × BFS + 8 matrices) | 44.0 | 33.1 |
| `unfold` (unfolding only) | 16.2 | 13.9 |
| `unfold` without the check (temporary variant, deleted) | 9.0 | – |
| `locate` (unfolding + 4 IDs + orientation) | 18.9 | 15.9 |
| `part_two_naive` | 284 | 266 |
| **`part_two`** | **78** | **63** |

Noise level: `locate_naive` went from 44.0 to 33.1 µs between runs, although its code stayed the
same.

`cargo time 6`: part 2 **61.6 µs** (part 1 46.8 µs), under load.

Why:
- **Most of the speed-up of the whole of part 2 (≈ 270 → ≈ 65 µs, ≈ 4×) is the parser from
  part 1** (naive `Lights::parse` ~240–330 µs vs. `Grid::parse` ~45–55 µs). Locating the position
  itself is small compared with parsing.
- **Row-by-row unfolding instead of 2 × BFS:** ~2–2.5× faster (33–44 → 16–19 µs). Both are
  O(number of lights); the difference is in the constant: BFS visits every light twice with a
  `VecDeque` queue and `Vec<Vec<usize>>` lists, the unfolding once over the flat `[u32; 4]`. How
  much of that is the data structure and how much the algorithm we did not measure separately
  (hypothesis: in part 1 the flat structure alone took BFS from 47 → 28 µs, a similar ratio).
- **Computing `M` instead of trying 8 matrices:** not measured separately; the estimate
  (hypothesis) is a difference of tens of ns, i.e. negligible. The main reason was to have a
  different method in the final version than in the naive one, so that they check each other.
- **Preallocation in `unfold`** (`top` directly with capacity for the whole unfolding, `bottom`
  for one row of the square): allocations 19 → 8 (DHAT). Time 16.2 → 13.9 µs, but each number is
  from a different run under a different load, so the speed-up **is not proven**.

Rejected / not tried:
- **Skipping the unfolding check** (`unfold_unchecked`, a temporary variant): 9.0 vs. 16.2 µs in
  the same run, i.e. the check costs ~7 µs (~10 % of the whole `part_two`). We kept it: without it
  a damaged input (missing or extra wire) could silently give a wrong answer instead of `None`,
  and the proof that "the unfolding is correct whatever was picked" rests on it.
- **Stop unfolding as soon as the 4 needed lights are placed:** not tried; it would save about
  half of `unfold` on average, but again without checking the whole grid.
- **General similarity transform** (different scale, skewed grid): deliberately not supported;
  the puzzle only talks about rotation and flipping; both versions reject such anchors (`None`),
  tests "double distance" and "skewed grid".

### Differences in behaviour between the naive and fast versions

On a valid rectangular grid (at least 2 × 2) they agree, including rejecting anchors on a line, a
missing ID, and anchors that do not match. The fast version additionally rejects a graph that is
not a grid (extra wire, missing wire, a second disconnected part, a triangle, a path); the naive
one may return some position on such input (not tested; it is the reference version for valid
inputs). The parser differences (duplicate wire, spaces) apply the same as in part 1.

### Tests

`cargo test --bin 06`: **13 tests** in total (8 from part 1, the rewritten `test_part_two` and 4
new ones):
- `test_part_two_example`: the example from the puzzle, light `7` → `(12, 22)`, plus all 9 lights
  of the example (positions worked out by hand from the picture), both versions;
- `test_part_two`: the real anchors do not fit the example grid (lights 1 and 3 would be too far
  apart) → `None` for both `part_two` and `part_two_naive`;
- `test_part_two_edge_cases`: the target is itself an anchor; the target does not exist; an anchor
  does not exist; anchors on one line (left column 4, 1, 3); the same anchor twice; double
  distance; a skewed grid;
- `test_part_two_rejects_broken_grids` (fast version): empty and broken input, five wires, an
  extra diagonal wire (rejected already by the parser because of the fifth wire), an extra wire
  between two corners (`4-2`) and across the middle row (`1-5`), which the parser lets through and
  only the check in `unfold` catches, a missing wire, a disconnected second part, a triangle, a
  path;
- `test_part_two_matches_naive_on_generated_grids`: rectangles 2 × 2, 3 × 3, 2 × 5, 5 × 2, 4 × 7,
  10 × 3, 9 × 9, 41 × 41, each with all 8 orientations and with small IDs, IDs ≥ 2²⁰ and ≥ 2⁴⁰;
  random anchors (not on a line), a random target and offset including negative coordinates. Both
  versions must return the position the generator knows. We extended the generator from part 1 so
  that it also returns the layout of the IDs (`generate_layout`); the part 1 tests did not change.
- Checking that the tests guard something: a deliberate sign error in `transform` broke 2 tests
  (the example and the generated grids); then reverted.

### Benchmark and profiling

- `cargo bench --bench day06`: newly `locate_naive`, `unfold`, `locate`, `part_two_naive`,
  `part_two` (only on the real input; the example does not fit the real anchors). Before
  measuring it checks that the naive and fast versions give the same result.
- `cargo solve 6 --dhat` → `dhat-heap-06-part2.json`:

| Version | total | allocations | peak |
|---|---|---|---|
| naive | 348,788 B | 1,737 | 179,024 B in 1,687 blocks |
| final | **71,572 B** | **8** | 57,948 B in 4 blocks |

  - **Final:** the parser's 4 allocations as in part 1 (57,948 B), `pos` (the position of each
    light, 1,681 × 4 B = 6,724 B), `top`/the unfolding (6,724 B), `bottom` (one row,
    42 × 4 B = 168 B) and the resulting `String` (8 B). The peak is still during parsing: the
    helper `DenseIndex` (14,048 B) is freed before unfolding, so graph + unfolding (~57.5 kB) does
    not exceed it. Before the preallocation in `unfold` it was 72,404 B in 19 blocks (gradual
    growth of `top` and `bottom`).
  - **Naive:** 1,681 adjacency lists as in part 1, the `HashMap` and the vectors `ids`/`neighbours`
    (gradual growth), 2 distance arrays from BFS (2 × 13,448 B) + queues, and a `Vec<Point>` with
    the coordinates (65,472 B in 10 blocks: `collect` from an `Option` iterator does not know the
    length in advance, so the array grows by doubling).

### Open questions

- Why does `unfold` take ~14–16 µs for 1,681 lights (~8–10 ns per light)? Hypothesis: random
  access to `pos` and `neighbours` (node numbers are in input order, not grid order) and array
  bounds checks. Not profiled.
- The numbers come from a very busy machine; the lead agent will rerun the benchmarks
  sequentially later.

### Result

On our input: the accepted position of light `2026`, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Simplification (2026-12-08)

Code clean-up without changing the answers (`tests/answers.rs`: 16/16). Criterion against a saved
baseline from the same day (median, µs, nothing else running).

- `Lights::corners()` is shared by `middle_naive` and `coordinates`; `turn(m, p)` (generic, `i64`
  and `i128`) replaces three hand-written rotation formulas (naive version, `transform`, test).
  The fallback for large IDs is `FxHashMap` instead of the std `HashMap`.
- **Accepted:** `Grid` keeps the ID → node index from parsing (`DenseIndex` or `FxHashMap`), so
  `nodes_of` looks up the 4 IDs in O(1) instead of a pass over all lights. `locate` 15.21 → 13.80
  µs (−10 %), `part_two` 58.2 → 57.8 µs; `parse` 42.5 → 42.3 and `part_one` 45.0 → 43.5 µs
  (noise).
