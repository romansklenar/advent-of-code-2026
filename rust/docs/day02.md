# Day 2: Fulminating Farmland

Solution: [`src/bin/02.rs`](../src/bin/02.rs) · benchmark: [`benches/day02.rs`](../benches/day02.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

> **Simplified on 2026-12-13:** of the four part-two versions only `part_two_naive` (the
> simulation) and the closed formula over a histogram remain; the formula, formerly
> `part_two_histogram`, is now `part_two`. The histogram simulation (`part_two_counts`) and the
> bit-mask formula (1.15 vs 2.13 µs, a gain of about one microsecond) were removed. The tables
> below are history. Why: `docs/lessons.md`, section 6.
> A/B measurement against the previous commit (alternating runs, two rounds): `part_two`
> 0.55 → 0.91 µs. We accept the 0.4 µs.

## Part 1

**Task:** the points along a track repeat in a cycle of six colours `r o y g b v r o y …`. A robot
stands on a red point and a program (the input, one long line of letters) tells it to which
*nearest* next point of a given colour it should drive. Sum the distance travelled.
Example from the puzzle `obbvb` → 1 + 3 + 6 + 1 + 5 = `16`.

### Algorithm

We number the colours r=0 … v=5. From colour `from` to colour `to` the distance is
`(to − from − 1) mod 6 + 1`: 1–5 steps forward, and the same colour means a full lap (6).
One pass over the program summing the distances is enough. Complexity O(n), memory O(1).

Observation: the distance depends only on *two adjacent letters* of the program (the current
position is always the colour from the previous instruction), not on the whole history.

### Optimisations and why

| Version | Time (criterion) | What changed |
|---|---|---|
| `part_one_naive` | 1.66 µs | `chars()` + `match` on the letter + `%` and a condition on every step |
| `part_one` | **0.84 µs** | two tables computed at compile time, a pass over bytes |

- **`COLOR_INDEX: [u8; 256]`:** byte → colour number with one memory read instead of a chain of
  comparisons in `match`. Invalid characters have the value `INVALID`.
- **`DISTANCE: [[u8; 6]; 6]`:** the distance for every pair of colours. Both the `%` and the
  "0 → 6" condition disappear. Note: `% 6` is a division by a *constant*, which the compiler
  replaces by multiplication and shifts on its own (a real division would cost tens of cycles).
  So the saving is smaller than it might seem.
- **We did not measure separately which part of the speed-up came from which change** (bytes
  instead of `chars()`, a table instead of `match`, a table instead of `%`). The 2× speed-up is
  their sum.
- **The tables are `const`:** the compiler computes them, so they cost nothing at run time. Inside a
  `const` block the loop must be `while`: `for` is not allowed there even in Rust 1.99 (error
  E0015, verified).
- **Bytes instead of `chars()`:** the input is ASCII; UTF-8 decoding is unnecessary work.

Rejected / not tried: SIMD, or a sum over a histogram of letter pairs. At 0.84 µs for ~1,000
characters (< 1 ns per character) it would not show.

### Tests

`cargo test --bin 02`:
- `test_part_one`: the example `obbvb` → 16;
- `test_part_one_more_examples`: `roygbv` → 11, `vbgyor` → 30, `vvvvvv` → 35, empty program → 0;
  always for both versions (the naive one serves as the reference implementation);
- `test_part_one_rejects_unknown_letters`: an unknown letter → `None`;
- `test_whitespace_matches_naive`: both versions (and both parts) skip only ASCII whitespace;
  a vertical tab `\x0b` or a non-breaking space is an invalid letter → `None`. Previously the naive
  version also skipped Unicode spaces via `char::is_whitespace`; after the code review it is as
  strict as the optimised one (`is_ascii_whitespace`);
- `test_distance_table`: checks the rows of the `DISTANCE` table.

### Benchmark and profiling

- `cargo bench --bench day02`: see the table above. The benchmark first checks that both versions
  give the same result.
- `cargo solve 2 --dhat`: **0 B, 0 allocations** – everything runs on the stack and in the tables.

## Sequential re-measurement

On 2026-12-08 we ran all benchmarks (`cargo bench --bench dayNN`, days 1–8) sequentially, one
after another (load average ≈ 2.5–4.5). Criterion median:

| Measurement | Time |
|---|---|
| `part_one_naive` | 1.666 µs |
| `part_one` | **0.844 µs** |

The conclusions from the tables above hold; the absolute numbers differ only by a few percent.

### After simplification (2026-12-08)

All eight benchmarks again, sequentially, one after another, with nothing else running (load
average ≈ 2.8–3.6), this time **after simplifying the code** (see "Simplification" at the end).
Both parts, criterion median; the table above stays as history.

| Measurement | Time |
|---|---|
| `part_one_naive` / `part_one` | 2.458 µs / **0.850 µs** |
| `part_two_naive` / `part_two_counts` / `part_two_histogram` | 452.97 / 5.168 / 1.404 µs |
| `part_two` | **0.843 µs** |

## Part 2

**Task:** we may rearrange the letters of the program freely (the count of each colour stays the
same). In every step the robot should get the instruction that moves it the *furthest* of all that
remain (a greedy rule). Compute how far the program rearranged this way travels, again starting on
red. Example from the puzzle `rybryb` → `rrbbyy` → `32`; further examples `vrvbvg` → 33,
`groovyyoyo` → 55, `roygbvroygbvroygbv` → 103.

Our input: colours r, o, g, b, v (there is no yellow in it).

### Algorithm (final: a closed formula)

From the colour `p` the robot stands on, the furthest is colour `p` again (a full lap, 6), then
`p − 1` (5), `p − 2` (4) and so on. This follows from the `DISTANCE` table: the distance is 6 minus
how many colours the target is *behind* us.

1. The robot stands on red, so it first uses up **all** red instructions (6 each).
2. When they run out, the furthest is the nearest colour *behind* it that still remains. It gets
   there in `6 − gap` and again uses up all of that colour's instructions (6 for each further one).
3. The colour it left is now empty, so it never returns to it. The robot therefore visits the
   colours only once, in the order r → v → b → g → y → o, skipping empty ones. It never passes
   red again.

So every instruction costs 6, except the transitions between groups. Their gaps add up to the
distance from red backwards to the last visited colour, i.e. to the lowest non-red colour `c`
(o=1 … v=5) present in the program:

> **result = 6 · n − (6 − c)**, or **6 · n** when the program contains only red.

Check on the examples: `rybryb` has n = 6 and lowest colour y (c = 2), so 36 − 4 = 32.
`groovyyoyo` has n = 10 and o (c = 1), so 60 − 5 = 55. Our input contains orange, so its answer is 6 · n − 5
(the value is in the gitignored `data/answers.txt`).

So we only need to know the **number of instructions** and **which colours occur**. We do not even
need to build the rearranged program. Complexity O(n) (one pass for the count and the letter
check), memory O(1).

### Optimisations and why

All versions are in the code (`pub`); the tests and the benchmark check that they give the same
result. Times are criterion medians from **one** run of `cargo bench --bench day02`. Seven other
agents were running in parallel at the time (load average ≈ 15–17), so the absolute numbers are
noisy and it only makes sense to compare the versions with each other within this run.

| Step | Function | Time | Complexity | What changed |
|---|---|---|---|---|
| 1. naive | `part_two_naive` | 459 µs | O(n²) | literal simulation: before every step it goes through all remaining instructions, picks the furthest and removes it (`swap_remove`) |
| 2. histogram + simulation | `part_two_counts` | 12.3 µs | O(6n) | only colour counts instead of a list; in every step it tries at most 6 colours, starting with the furthest |
| 3. formula over a histogram | `part_two_histogram` | 2.13 µs | O(n) | no simulation, just `6·n − (6 − c)`; computing the histogram alone (`color_counts`) takes 1.95 µs |
| 4. **final:** formula over a bit mask | `part_two` | **1.15 µs** | O(n) | instead of a histogram just a 6-bit mask of seen colours and a count |

For comparison, `part_one` in the same run: 1.12 µs. So the final part 2 is as fast as part 1:
both do one pass over the input with the `COLOR_INDEX` table.

Why, and what we learnt:
- **Step 1 → 2 (≈ 37×):** for each of the n instructions the naive version goes through all the
  remaining ones, so roughly n²/2 comparisons. The histogram has only 6 bins, so the
  choice in one step costs at most 6 tries. A better data structure, the same algorithm.
- **Step 2 → 3 (≈ 6×):** the observation that the greedy robot visits each colour only once
  removes the simulation entirely. Only reading the input remains. A better algorithm beats
  micro-optimisation.
- **Step 3 → 4 (≈ 1.9×):** the formula does not need the counts of the individual colours, only
  whether a colour occurs. `seen |= 1 << colour` and `total += 1` are register operations. The
  lowest non-red colour is the lowest set bit above red (`(seen >> 1).trailing_zeros()`).
  *Hypothesis* (we did not check the machine code): with the histogram, `counts[colour] += 1` reads
  and writes memory, and when several equal colours come in a row, each increment has to wait for
  the previous write (a store → load dependency). The mask has no such dependency. In an earlier,
  also noisy run the mask came out at 0.91 µs vs. 2.48 µs for the histogram, so the difference is
  repeatable.
- **The input check stayed:** an unknown letter → `None`, as in part 1. Without the check we could
  take just the input length and search for the individual colours (e.g. `memchr`), but we would
  give up detecting a broken input. **We did not try it**; it would only hypothetically be faster
  and at ~1 µs it has no practical significance.

Rejected attempts: none in the true sense. The histogram (step 3) worked; it was just beaten by the
mask (step 4). It stayed in the code as an intermediate step for the benchmark.

### Tests

`cargo test --bin 02` (11 tests, 6 of them for part 2). All part 2 tests except the last one check
both versions (`part_two`, `part_two_naive`; until 2026-12-13 also `part_two_histogram` and
`part_two_counts`):
- `test_part_two`: the example from the puzzle in `data/examples/02-2.txt` (read via
  `read_file_part("examples", DAY, 2)`) → 32;
- `test_part_two_more_examples`: the remaining three examples from the puzzle (33, 55, 103);
- `test_part_two_edge_cases`: empty program and whitespace only → 0; red only (`rrr` → 18);
  a single instruction `o` → 1 and `v` → 5; whitespace in the middle; an unknown letter and an
  upper-case `R` → `None`;
- `test_part_two_matches_naive_on_all_short_programs`: **all** programs of length 0–6 over six
  colours (55,987 programs); the fast versions must agree with the naive one. Without any
  randomness this also covers programs without red, with a single colour or with missing colours;
- `test_part_two_matches_naive_on_long_program`: a deterministic pseudo-random program of 2,000
  letters (the shared generator `advent_of_code::rng::XorShift`, no extra dependency in
  `Cargo.toml`);
- `test_color_counts`: the histogram and rejection of an unknown character.

### Verifying the result

- On the real input all four versions give the accepted answer (the benchmark checks this with `assert_eq!`
  before measuring).
- An independent Python script (outside the repository, run with `python3 -I`) literally simulates
  the greedy rule over a list of the remaining letters, verifies the four examples from the puzzle
  and also returns the accepted answer on the input.
- Manual calculation with the formula 6 · n − 5 gives the same value.

### Benchmark and profiling

- `cargo bench --bench day02`: measures both versions of each part (until 2026-12-13 also
  `part_two_counts`, `color_counts` and the bit-mask formula; see the table above). Before
  measuring it checks that the naive and optimised versions give the same result.
- `cargo time 2`: part 1 and part 2 both 1.2 µs.
- `cargo solve 2 --dhat`: `dhat-heap-02-part2.json` shows **0 B in 0 allocations**. The final
  version only keeps a mask and a counter on the stack. (The naive version would allocate a
  `Vec<usize>` with the remaining colours, an estimated n × 8 B. That is a calculation,
  not a measurement: DHAT profiles only `part_two`.)

### Open questions

- The store → load dependency hypothesis for the histogram (step 3 vs. 4) has not been verified by
  looking at the machine code or with a profiler.
- The times come from a run under heavy load. The main order (naive ≫ histogram + simulation ≫
  formula) is clear; the ratio of steps 3 and 4 needs to be confirmed by a sequential
  re-measurement.

### Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Simplification (2026-12-08)

Code clean-up without changing the answers (`tests/answers.rs`: 16/16). Criterion against a baseline
saved the same day (median, µs, nothing else running).

- The three loops (`part_one`, `color_counts`, `part_two`) and `parse_colors` share the classifier
  `colors()`: an iterator of `Option<u8>` over bytes (whitespace is skipped, an unknown character =
  `None`). The part 2 tests call a single function `assert_part_two`, which checks all four
  versions; two hand-written loops disappeared. The long random program is generated by `XorShift`.
- `part_one` 0.842 → 0.846, `part_two` 0.844 → 0.844 (unchanged).

## Best variant: the reference (2026-12-19)

The "best per language" benchmark needs no separate code for this day: `part_one` / `part_two`
are both the shared reference algorithm (`../../docs/algorithms.md`) and the fastest Rust version
we have, so there is no `best` module. `tests/answers.rs` lists the day under `best = reference:`
and checks it once.
