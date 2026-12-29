# Day 2: Fulminating Farmland

Solution: [`src/bin/02.rs`](../src/bin/02.rs) · benchmark: [`benches/day02.rs`](../benches/day02.rs) ·
other languages: [Go](../../go/docs/day02.md), [Swift](../../swift/docs/day02.md),
[Kotlin](../../kotlin/docs/day02.md), [Python](../../python/docs/day02.md),
[Elixir](../../elixir/docs/day02.md), [Elm](../../elm/docs/day02.md),
[Ruby](../../ruby/docs/day02.md), [Rattle](../../rattle/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Reference and best variant

`part_one` / `part_two` are the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md))
and also the fastest Rust version we have, so there is no `best` module; `tests/answers.rs` lists
the day under `best = reference:`. The naive twins (`part_one_naive`, `part_two_naive`) are the
test oracles.

**Contract:** only ASCII whitespace is skipped (anywhere); any other byte that is not one of
`roygbv` (including upper case, a vertical tab or a no-break space) gives `None`. An empty program
travels 0.

## Part 1

**Task:** the points along a track repeat in a cycle of six colours `r o y g b v r o y …`. A robot
stands on a red point and a program (one line of letters) tells it to which *nearest* next point
of a given colour it should drive. Sum the distance travelled. Example `obbvb` → 1 + 3 + 6 + 1 + 5
= `16`.

**Algorithm:** with colours r=0 … v=5, the distance from `from` to `to` is
`(to − from − 1) mod 6 + 1` (1–5 steps forward, the same colour a full lap of 6). It depends only
on two adjacent letters, so one pass sums it. `part_one` reads bytes through two compile-time
tables (`COLOR_INDEX`, `DISTANCE`); the naive twin uses `chars()`, `match` and `%`. O(n), O(1)
memory, no allocation (DHAT: 0 B).

| Version | Time (criterion) |
|---|---|
| `part_one_naive` | 1.66 µs |
| `part_one` | **0.84 µs** |

The 2× speed-up is the sum of bytes instead of `chars()`, a table instead of `match` and a table
instead of `% 6` (a division by a constant, which the compiler already turns into a multiply); we
did not measure them separately. Not tried: SIMD or a histogram of letter pairs; below 1 ns per
letter it would not show.

## Part 2

**Task:** the letters of the program may be rearranged freely; in every step the robot takes the
remaining instruction that moves it the *furthest* (greedy). How far does it travel, starting on
red? Examples: `rybryb` → `32`, `vrvbvg` → 33, `groovyyoyo` → 55, `roygbvroygbvroygbv` → 103.

**Algorithm (closed form over the colour counts):** from colour `p` the furthest target is `p`
again (6), then `p − 1` (5), and so on. So the robot first uses up all red instructions, then steps
back to the nearest colour that is left and uses it up, visiting r → v → b → g → y → o once and
never passing red again. Every instruction costs 6 except the backward gaps, which add up to the
distance from red back to the lowest non-red colour `c` (o=1 … v=5) in the program:

> **result = 6 · n − (6 − c)**, or **6 · n** when the program contains only red.

Check: `rybryb` has n = 6 and c = 2 (y): 36 − 4 = 32. `groovyyoyo`: n = 10, c = 1: 60 − 5 = 55.
O(n) for the counts (`color_counts`), O(1) memory. The naive twin simulates the greedy rule
literally, O(n²).

Verified independently by a Python script (outside the repo) that simulates the greedy rule: the
four examples and the accepted answer.

### Measurements (history)

One run of `cargo bench --bench day02` with seven other agents busy (load ≈ 15–17), so only the
ratios mean something. Steps 2 and 4 were removed on 2026-12-13 (`docs/lessons.md`, section 6);
step 3 is today's `part_two`:

| Step | Then | Time | Complexity | What changed |
|---|---|---|---|---|
| 1. naive | `part_two_naive` | 459 µs | O(n²) | literal simulation, scan all remaining instructions per step |
| 2. histogram + simulation | `part_two_counts` | 12.3 µs | O(6n) | colour counts, at most 6 tries per step |
| 3. formula over a histogram | `part_two_histogram` → `part_two` | 2.13 µs | O(n) | no simulation; the histogram alone took 1.95 µs |
| 4. formula over a bit mask | (removed) | 1.15 µs | O(n) | a 6-bit mask of seen colours and a count |

- 1 → 2 (≈ 37×): a better data structure, the same algorithm. 2 → 3 (≈ 6×): a better algorithm.
- 3 → 4 (≈ 1.9×): the formula needs only *which* colours occur. Hypothesis, not checked in the
  machine code: `counts[colour] += 1` has a store → load dependency on runs of equal letters, the
  mask does not. Removed anyway, as the gain is about one microsecond.
- Sequential re-measurement (2026-12-08, quiet, load ≈ 2.8–3.6): `part_two_naive` 452.97 µs,
  `part_two_counts` 5.168 µs, `part_two_histogram` 1.404 µs, bit mask 0.843 µs; `part_one_naive`
  / `part_one` 2.458 / 0.850 µs. A/B on 2026-12-13 after the simplification: `part_two`
  0.55 → 0.91 µs, accepted.
- Not tried: dropping the letter check and counting colours with `memchr`; it would give up
  detecting broken input for a gain far below a microsecond.

## Tests

`cargo test --bin 02`: the puzzle's examples (part two's first from `data/examples/02-2.txt`),
edge cases (empty, only red, single letters, whitespace, unknown letters), the `DISTANCE` rows,
and agreement with the naive twin on every program of length 0–6 and on one long pseudo-random
program.

## Open questions

- The store → load hypothesis (step 3 vs. 4) was never checked with a profiler or the machine code.
