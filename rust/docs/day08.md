# Day 8: Word Pass

Solution: [`src/bin/08.rs`](../src/bin/08.rs) · benchmark: [`benches/day08.rs`](../benches/day08.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Part 1

**Task:** we have a short string of letters (the *seed*) and two numbers: the start and the length of a
password. The string grows in steps: in step `n` (from 1) we take `n` letters starting at the `n`-th
letter, reverse them and append them to the end. We keep growing the string until it contains the
whole password, then read the password from it (the start counts from 1). The example from the
puzzle: seed `abcde`, after 11 steps the string has 71 letters and the password of length 8 starting
at letter 60 is `dceacbed`.

Our input: the seed has 8 letters, the password starts at letter 1,239 and has 16 letters. The string
must therefore have at least 1,254 letters, which is 50 steps and 1,283 letters.

### Length after `k` steps

Step `n` appends `n` letters, so after `k` steps the string has
`s + T(k)` letters, where `s` is the seed length and `T(k) = 1 + 2 + … + k = k(k + 1)/2`
(a triangular number). The length grows quadratically: a million letters take only ~1,414 steps.

Watch out for a seed of length 1: step 1 turns `x` into `xx`, but step 2 needs 3 letters (two from
the 2nd letter) and the string has only 2. Such a string never grows again and both versions return
`None`. For `s ≥ 2`, step `n` needs letters up to index `2n − 2`, and those always exist
(`2n − 1 ≤ s + T(n − 1)` holds for all `n` when `s ≥ 2`; the tests check this too).

### Algorithm 1: build the string (`part_one_naive` and variants)

Straight from the puzzle: a `Vec<u8>` with the seed; each step appends `n` letters in reverse until it
is long enough, then the window is cut out.

**Complexity:** time and memory O(`start + length`), i.e. proportional to the length of the whole
string up to the end of the password.

### Algorithm 2 (final): mapping a position back into the seed (`letter_at`)

We do not build the string at all. Every letter of the password is a copy of some earlier letter,
which is in turn a copy of an earlier one, until we reach the seed. So it is enough to compute *where*
the letter at a given position comes from.

Derivation step by step (positions count **from 0**):

1. The seed occupies positions `0 … s − 1`.
2. Before step `n` the string has `s + T(n − 1)` letters, so the block of step `n` occupies positions
   `s + T(n − 1) … s + T(n) − 1` (that is `n` positions).
3. Step `n` copies `n` letters "from the `n`-th letter", i.e. (from 0) positions `n − 1 … 2n − 2`,
   in reverse. The letter at offset `j` in the block (`j = 0 … n − 1`) is therefore the letter from
   position `(n − 1) + (n − 1 − j) = 2(n − 1) − j`.
4. For a position `p ≥ s` let `q = p − s` (which appended letter it is) and `k = n − 1`.
   We look for the block, i.e. `k` such that `T(k) ≤ q < T(k + 1)`, in other words **the largest `k`
   with `T(k) ≤ q`**. Then `j = q − T(k)` and the new position is `p' = 2k − j`.
5. Repeat while `p' ≥ s`. Then the result is `seed[p']`.

Check on the example (`s = 5`): `p = 6` → `q = 1`, `k = 1` (`T(1) = 1 ≤ 1 < 3`), `j = 0`,
`p' = 2` → `c`. The string `abcdea`**`c`**`b…` confirms it. The test
`test_letter_at_matches_example_string` checks all 71 positions of the example this way.

**How to find `k` without a loop (`full_steps`):** `T(k) ≤ q ⇔ k² + k ≤ 2q ⇔ (2k + 1)² ≤ 8q + 1`.
The largest such `k` is therefore `k = (⌊√(8q + 1)⌋ − 1) / 2`, where `⌊√x⌋` is the integer square
root (`u128::isqrt` from the standard library). It is exact, with no rounding as with `f64`.
`8q + 1` does not fit into `u64` for `q` close to `u64::MAX`, so we compute in `u128`. The test
`test_full_steps_near_u64_max` checks the block boundaries at the start and right at the top near
`u64::MAX`.

**How many jumps it costs:** `p ≈ s + k²/2` and `p' ≤ 2k`, so `p' ≲ 2√(2p)`. Each jump roughly
takes the *square root* of the position, so the number of jumps grows as `log log p`. Computed paths
for our seed (`s = 8`):

| Position (from 0) | Path | Jumps |
|---|---|---|
| 1,238 (start of the password) | 1,238 → 93 → 17 → 3 | 3 |
| 999,999 | 999,999 → 1,826 → 70 → 13 → 2 | 4 |
| 10¹⁸ | 10¹⁸ → 1,593,684,271 → 96,845 → 621 → 50 → 10 → 1 | 6 |
| `u64::MAX` ≈ 1.8 · 10¹⁹ | … → 9,401,949,891 → 162,870 → 1,013 → 73 → 10 → 1 | 6 |

For all 16 letters of our password it takes 3–4 jumps.

**Complexity:** time O(`length · log log start`), extra memory O(1) (only the resulting `length`
bytes). It works even for `start` around 10¹⁸, where the naive version would need exabytes of memory
(test `test_huge_start`).

### Optimisations and why

Criterion times on the real input, all versions in **one** run of `cargo bench --bench day08`.
The machine was loaded by parallel builds (4 other agents) during the measurement, so the absolute
numbers are noisy; only comparing the versions with each other makes sense. The group `day08_far`
uses the same seed, but the password starts at the millionth letter (a string of 1,000,413 letters),
to show how the versions scale.

| Version | `day08` (start 1,239) | `day08_far` (start 10⁶) | DHAT (start 1,239) | What changed |
|---|---|---|---|---|
| `part_one_naive` | 1.21 µs | 580 µs | 4,104 B / 10 allocations | `push` byte by byte, `Vec` grows by doubling |
| `part_one_with(extend_prealloc)` | 0.85 µs | 504 µs | – | exact capacity up front (`final_len`) |
| `part_one_with(extend_within)` | 0.71 µs | 54 µs | – | + `extend_from_within` and `reverse` of the whole block |
| **`part_one`** (mapping back) | **0.42 µs** | **0.66 µs** | **16 B / 1 allocation** | the string is not built at all |

Of that, `parse` alone costs ~0.1 µs. One cold run of `cargo solve 8 --release`:
5.0 µs before, 2.3 µs after; `cargo time 8`: 629 ns (average over 1.5 million repetitions).

Why, and what we learnt:
- **Preallocation helped little** (1.21 → 0.85 µs; on a million letters 580 → 504 µs, which is
  within noise). A growing `Vec` doubles its capacity, so there are only log₂(n) (here 8)
  reallocations and < 2n bytes copied in total. The main cost is therefore elsewhere. **Hypothesis**
  (not profiled, we did not read the machine code): it is the byte-by-byte `push`, where each `push`
  checks the capacity and `text[i]` checks the bounds. The next row of the table supports it: when
  `push` is replaced by copying the whole block, the speed-up is 10×.
- **`extend_from_within` + `reverse` helped 10× on the large input** (504 → 54 µs). Instead of `n`
  individual `push` calls it is one `memcpy` of the block and an in-place reversal, both in a tight
  loop without checks, which the compiler can process in larger chunks. On the small input (blocks
  ≤ 50 B) the gain is smaller. That the compiler vectorises `reverse` is a **hypothesis**; we did not
  check the machine code.
- **Mapping back** is a different algorithm and wins everywhere: on the real input ~3× against the
  naive version, at start 10⁶ ~900× (580 µs → 0.66 µs), and the time barely grows with `start`. One
  letter costs ~16 ns (position 1,238), ~31 ns (10⁶), ~87 ns (10¹⁸); group `day08_letter_at`.
  A better algorithm beats micro-optimising the string building.
- **Resulting `Vec` with exact capacity:** the first version of `password` was
  `(begin..end).map(…).collect::<Option<Vec<u8>>>()`. DHAT showed 24 B in 2 allocations:
  `collect` through `Option` does not know the length up front (the lower size bound is 0), starts
  with 8 B and then doubles to 16 B. `Vec::with_capacity(length)` + a loop with `?` → 16 B in
  1 allocation. It made no measurable difference in time (421 vs. 424 ns, within noise).

### Rejected attempts

- **Fast path via `u64::isqrt`** (for `q < 2⁶⁰`, otherwise `u128`): `letter_at` got ~15 % faster,
  but the whole `part_one` came out ~12 % *slower* in the same run. The result was ambiguous and
  measured under load, and the extra branch complicates the code, so we stayed with `u128`. (Maybe
  worth re-measuring on a quiet machine.)
- **Square root via `f64` with a ±1 correction** (`sqrt` is a single CPU instruction, followed by
  loops that adjust `k` exactly according to `T(k)` in `u128`): slower, `part_one` 674 ns instead of
  421 ns, `letter_at` at position 1,238 26 ns instead of 16 ns (only at 10¹⁸ was it comparable, 78
  vs. 87 ns). The correcting comparison of `T(k)` in `u128` costs more than the hardware square root
  saves. Moreover `f64` has only 53 bits of mantissa, so without the correction it would give the
  wrong `k` for large `q`.

### Tests

`cargo test --bin 08` (11 tests for part 1; 15 in total with part 2, see below):
- `test_part_one`: the example from the puzzle, naive and final version;
- `test_extend_steps_from_statement`: intermediate states after steps 1–3 and the whole 71-letter
  string after 11 steps, for all three string builders;
- `test_letter_at_matches_example_string`: mapping back for every position of the example;
- `test_prealloc_is_exact`: `final_len` = the actual final length of the naive version, and the `Vec`
  never reallocates (`capacity == len`);
- `test_all_windows_match_naive`: every window (start 1–90, length 0–12) over the example and 16
  random seeds of length 1–8 (shared generator `advent_of_code::rng::XorShift`, the project has no
  `rand`); all four versions must give the same result, including `None`;
- `test_letter_at_matches_naive_on_long_strings`: 200,000 letters for 9 random seeds, letter by
  letter against the built string;
- `test_edge_cases`: start 1, a window inside the seed, an empty window, a seed of length 1 (`xx`,
  then `None`), a seed of length 2;
- `test_full_steps_near_u64_max`: `full_steps` exactly at block boundaries, including near
  `u64::MAX`;
- `test_huge_start`: passwords from position 10¹⁸ and from `u64::MAX − 16` (the window ends exactly
  at the end of `u64`) and an overflowing window end → `None`. The naive version cannot be used as a
  check here, so the test has its own independent "oracle": it finds the step by **binary search**
  over the exact `T(k)` (not via `isqrt` like `full_steps`), jumps back only while the position is
  ≥ 200,000 (2 jumps are enough) and reads the letter from the naively built start of the string.
  The seed in the test is made up (`abcdefgh`); the real input does not belong in the code;
- `test_parse_rejects_missing_fields`: missing field, start 0, empty seed, unknown line;
- `test_parse_skips_blank_lines`: blank lines (including ones with only spaces or `\r`) at the start
  and at the end, and `\r\n`, change nothing, in both parts and both versions. Previously `parse`
  returned `None` on a blank line (missing `:`), so an input with an extra blank line failed.
  Blankness is checked only for a line without `:`, so ordinary lines cost nothing extra: the first
  version with `filter(|l| !l.trim().is_empty())` slowed `parse` from 90 to 108 ns, this one does not
  (90 → 89 ns, `part_one` 402 → 402 ns, `part_two` 328 → 333 ns, within noise).

### Benchmark and profiling

- `cargo bench --bench day08`: groups `day08` (real input), `day08_far` (start 10⁶) and
  `day08_letter_at` (one letter at positions 1,238, 10⁶, 10¹⁸). Before measuring it checks that all
  versions give the same result.
- `cargo solve 8 --dhat` (report `dhat-heap-08-part1.json`):
  - **before** (naive): 4,104 B in 10 allocations, peak 2,064 B in 2 blocks. Breakdown: the `Vec`
    grows 8 → 16 → 32 → … → 2,048 B (capacities 8 + 16 + … + 2,048 = 4,088 B in 9 allocations; 1,283 B
    were needed) + 16 B for the resulting `String`. Peak 2,064 B = the 2,048 B buffer + the 16 B copy
    of the password (`to_vec`) while the whole string is still alive. That the old and new buffers are
    not added up during a reallocation (DHAT treats it as one operation) is **derived from the
    numbers**, not from the DHAT documentation; it does, however, match 4,104 B / 10 blocks / peak
    2,064 B exactly.
  - **after** (mapping back): 16 B in 1 allocation, which is just the password itself
    (`String::from_utf8` takes over the `Vec` buffer without copying).
  - We did not measure the `extend_prealloc`/`extend_within` variants with DHAT; the expectation (not
    computed by the tool, just an estimate) is 1,283 + 16 B in 2 allocations.

### Open questions

- Would `full_steps` get faster with a different square root computation (e.g. `u64::isqrt` or an
  estimate from the previous jump)? The measurement under load was ambiguous, see rejected attempts.
- ~~Neighbouring letters of the password mostly lie in the same block and map to neighbouring
  positions in reverse, so whole runs could be mapped at once instead of letter by letter.~~ Solved in
  part 2: `password_runs` / `fill_runs` (see "Algorithm 3" below) maps whole runs and is now the final
  version of part 2. Part 1 stayed with letter-by-letter `password` (16 letters, negligible
  difference).

### Result

On our input: the accepted password, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Sequential re-measurement

The tables above were produced under load (five agents measuring at the same time). On 2026-12-08 we
ran all benchmarks (`cargo bench --bench dayNN`, days 1–8) again sequentially, one after another
(load average ≈ 2.5–4.5). Criterion median:

| Measurement | Time |
|---|---|
| `part_one_naive` | 1.17 µs |
| `part_one_prealloc` / `part_one_within` | 794 / 636 ns |
| `part_one` (mapping back) | **402 ns** |
| start 10⁶: naive / within / mapping back | 490 µs / 52.5 µs / 657 ns |
| `letter_at` at position 1238 / 10⁶ / 10¹⁸ | 15.6 / 29.5 / 81.9 ns |

The conclusions from the tables above hold; the absolute numbers differ only by a few per cent.

### After simplification (2026-12-08)

All eight benchmarks again, sequentially, one after another, with nothing else running (load
average ≈ 2.8–3.6), this time **after simplifying the code** (see "Simplification" at the end). Both
parts, criterion median; the table above stays as history.

| Measurement | Time |
|---|---|
| `part_one_naive` / `prealloc` / `within` | 1.199 µs / 840 / 636 ns |
| `part_one` | **400 ns** |
| `part_two_naive` / letter by letter / `part_two` | 21.08 ms / 1.25 µs / **340 ns** |
| long password (10,000 letters): letter by letter / runs | 734 / 71.5 µs |

## Part 2

**Task:** the same seed, the same growing algorithm and password length, only the start of the
password moves 10¹⁴ (a hundred trillion) letters further. The example from the puzzle: seed `abcde`,
start 60 + 10¹⁴, 8 letters → `edebcaac`.

Building the string naively is out of the question here: the string would need ~10¹⁴ bytes, i.e.
**100 TB**, even for the example. Mapping back from part 1 (`letter_at`) has no problem with the
position, though: the number of jumps grows only as `log log p`. Part 2 is therefore mainly about how
to **verify the result independently**, and about one optimisation that made no sense in part 1.

### Overflow and types

- Position 10¹⁴ + 1,238 fits into `u64` with a huge margin (`u64::MAX ≈ 1.8 · 10¹⁹`).
  `full_steps` computes `8q + 1` in `u128` anyway, so it is exact here too.
- The offset is added with `checked_add` (`shifted_password`): `parse` accepts a start up to
  `u64::MAX`, and a plain `+` would panic in a debug build. Such an input returns `None` (test
  `test_part_two_edge_cases`).
- The return type is `Option<String>` as in part 1 (the password is letters, not a number).

### Algorithm 1: one jump + a built prefix (`part_two_naive`, `password_naive`)

The simplest thing that can still be computed. Derivation:

1. The letter at position `p ≥ s` is a copy of the letter at position `2k − j` (see part 1), where
   `k` is the block and `j` the offset in it.
2. For `p ≈ 10¹⁴`, `k ≈ √(2p) ≈ 1.41 · 10⁷`, so `2k − j ≤ 2k ≈ 2.83 · 10⁷`.
3. So **one** jump back is enough, followed by reading from a string built naively (`extend_naive`)
   up to a length of ~2.8 · 10⁷ letters, i.e. ~28 MB. That is feasible.
4. We find block `k` without a square root: we walk the steps one by one (`block_start += k + 1`)
   until the position lies in the block. For the next letters of the password we continue from the
   block found.

**Complexity:** time and memory O(`√begin + length`): ~1.4 · 10⁷ iterations of the block search and
~2.8 · 10⁷ bytes of string. On the real input ~29 ms (release). This is the "naive" reference
version: a different way to the block (a linear walk instead of `isqrt`), and the letters are read
from an actually built string.

### Algorithm 2: mapping back letter by letter (`password` from part 1)

`shifted_password(input, OFFSET, password)`: the same as `part_one`, only the start is shifted. Paths
(positions from 0, `s = 8`):

| Position | Path | Jumps |
|---|---|---|
| 10¹⁴ + 1,238 (start of our password) | → 26,533,220 → 13,326 → 209 → 27 → 6 | 5 |
| 10¹⁴ + 59 (start of the password in the example, `s = 5`) | → 26,534,396 → 12,147 → 258 → 44 → 13 → 4 | 6 |

Each letter therefore costs 5–6 jumps, and each has a `u128::isqrt`. Computed with a script (a
replica of the algorithm in Python): for our 16 letters that is **89 square roots**, for the
8 letters of the example 50.

**Complexity:** time O(`length · log log begin`), memory only the resulting `length` bytes.

### Algorithm 3 (final): mapping whole runs (`part_two`, `password_runs`)

This was an open question from part 1. Observation: inside one block, neighbouring positions map to
neighbouring positions **in reverse** (offset `j` → `2k − j`, offset `j + 1` → `2k − j − 1`). A run of
the password that lies in block `k` at offsets `j … j + n − 1` is therefore a reversed copy of the run
`2k − j − (n − 1) … 2k − j`. The function `fill_runs`:

1. Copies the part of the window that lies in the seed directly.
2. Otherwise computes `k` and `j` for the first position (one `isqrt`), takes `n` = how many letters
   of the window remain until the end of the block (`k − j + 1`, at most the rest of the window).
3. Fills that run **recursively** from the target run and then reverses it in place (`reverse`).
4. Continues with the rest of the window (the next block).

At the 10¹⁴ level the blocks have ~1.4 · 10⁷ letters (from our start, 12,391,086 letters remain until
the end of the block), so the 16-letter window fits entirely into one block and one square root is
computed instead of 16. The window splits only when it hits a block boundary. Computed with a replica
of `fill_runs` in Python for our start: at the levels 10¹⁴, ~2.7 · 10⁷ and ~13,000 the window stays
whole (1 square root per level); it splits only at level ~200 (pieces of 4 + 12 letters) and below;
**15 square roots** in total instead of 89. For the example also 15 instead of 50. The recursion is as
deep as the number of jumps (~5–6); at each level a window of length `L` splits into at most
`⌈L / block length⌉ + 1` pieces.

**Complexity:** O(`number of runs · log log begin + length`), for a short password practically
O(`log log begin + length`); memory only the resulting `length` bytes (the recursion works directly
in sub-slices of the result and allocates nothing else).

### Optimisations and why

Criterion times, one set of `cargo bench --bench day08 -- day08_part2`. **Note:** the machine was
heavily loaded (load average ≈ 22, seven other agents compiling and measuring at the same time), so
the absolute numbers are noisy; only comparing versions within the same run makes sense. The lead will
re-measure them sequentially later.

| Version | `day08_part2` (16 letters from 10¹⁴ + 1,239) | `day08_part2_long` (10,000 letters) | DHAT | What changed |
|---|---|---|---|---|
| `part_two_naive` | 28.7 ms | – | not measured (estimate below) | 1 jump + 28 MB of string |
| `part_two_per_letter` (`password`) | 1.51 µs | 1.01 ms | – | mapping back letter by letter |
| **`part_two`** (`password_runs`) | **437 ns** | **117 µs** | **16 B / 1 allocation** | mapping whole runs |

The first (discarded) set of measurements, also under load: 1.55 µs → 518 ns and 1.02 ms → 132 µs;
the ratios match. `cargo solve 8 --release` (one cold run): part 2 1.7 µs (with `password` 2.5 µs).
`cargo time 8`: part 2 400 ns (average over ~2 million repetitions), part 1 501 ns.

Why, and what we learnt:
- **Mapping back letter by letter is ~19,000× faster than the naive version** (28.7 ms → 1.51 µs)
  and does not need 28 MB of memory. The naive version spends its time mainly building the 28 MB
  string byte by byte and searching for the block linearly (1.4 · 10⁷ iterations); that is a
  **hypothesis** based on the operation counts, we did not profile which of the two dominates.
- Compared with part 1 (0.42 µs), `part_two_per_letter` is ~3.5× slower: 5 jumps instead of 3–4 and
  square roots of larger numbers. That `u128::isqrt` is more expensive for larger numbers is a
  **hypothesis** (`day08_letter_at` in part 1 suggests it: 16 ns at position 1,238, 87 ns at 10¹⁸).
- **Mapping runs is ~3.5× faster on 16 letters** (1.51 µs → 437 ns) and ~8.7× on 10,000 letters
  (1.01 ms → 117 µs). Instead of 89 square roots (16 letters × 5–6 jumps) there are 15: one per run
  per level (computed, see above). That saving square roots is exactly what explains the speed-up is
  a **hypothesis** (the order of magnitude matches, we did not profile). The only addition is
  `reverse` of short runs, which is cheap. On 10,000 letters it comes to ~12 ns per letter; the rest
  of the time is **probably** (not measured) the low levels, where blocks are short and the window
  splits into many pieces.
- We did not switch part 1 to `password_runs`: the brief was not to change its behaviour, and with
  3–4 jumps the gain would be smaller (not measured).

### Rejected attempts

- **Building the whole string** (`part_one_naive` with a shifted start): 10¹⁴ bytes ≈ 100 TB, not
  possible even for the example. That is why `part_two_naive` makes one jump.
- **`u64::isqrt` instead of `u128`** (for `q < 2⁶⁰`, here `q ≈ 10¹⁴`): in part 1 it was ambiguous,
  and after switching to mapping runs only 15 square roots are computed, so it would save at most tens
  of ns (estimate). We did not measure it again (open question).

### Verifying the result independently

1. `part_two_naive` == `part_two` == `password` on the real input (the benchmark checks this with
   `assert_eq!` before measuring) and on the example, where the puzzle gives the answer directly
   (`edebcaac`, test `test_part_two`). The example is the only check from a primary source that would
   catch a mix-up of 0-based and 1-based indexing at this scale.
2. A short Python script (outside the repository, `python3 -I`, arbitrary-precision integers): it
   builds the string by simulation with `bytearray` slices, finds the block by **binary search** over
   `T(k)` (no square root) and checks `T(k) ≤ q < T(k + 1)`, then makes one jump and reads from the
   built string. It verifies itself on the example (part 1 `dceacbed`, part 2 `edebcaac`), and on our
   input it gives the accepted answer for part 1 and the same as Rust for part 2.

### Tests

`cargo test --bin 08` now has **16 tests** (11 from part 1 + 4 new ones, `test_part_two` is
rewritten, and `test_parse_skips_blank_lines` from the code review):
- `test_part_two`: the example from the puzzle (`edebcaac`) for all three versions;
- `test_offset_zero_is_part_one`: with offset 0 all three reader functions give the part 1 result;
- `test_readers_match_built_string`: all three reader functions against a naively built string
  (20,000 letters) for 9 seeds, starts 0–399 (including inside the seed) and around 19,000, lengths
  0–300, so the windows cross block boundaries and the end of the seed;
- `test_readers_agree_far_away`: position 10¹², a window across a block boundary just near 10¹² and
  10¹⁴ + 1,238 for 7 random seeds; the string cannot be built there, but `password_naive` builds only
  ~√position;
- `test_part_two_edge_cases`: a seed of length 1 (`None` for 10¹⁴, `xx`, `None` for 3 letters), a
  start near `u64::MAX` (the offset overflows → `None`, no panic), an empty window.

### Benchmark and profiling

- `cargo bench --bench day08`: new groups `day08_part2` (naive / letter by letter / runs on the real
  input; the naive one has `sample_size(10)` because one iteration takes tens of ms) and
  `day08_part2_long` (10,000 letters from 10¹⁴ + 1,238). Before measuring it checks that the versions
  give the same result.
- `cargo solve 8 --dhat` → `dhat-heap-08-part2.json`: **16 B in 1 allocation**, both the peak and
  the end at 16 B. That is just the resulting password: `vec![0; length]` in `password_runs`, which
  `String::from_utf8` takes over without copying. The recursion allocates nothing.
- We do not measure the naive version with DHAT (`cargo solve --dhat` profiles only `part_two`).
  **Estimate** (not computed by the tool): a `Vec` of targets 16 × 8 = 128 B and a string of
  ~2.8 · 10⁷ B, which with capacity doubling ends at 2²⁵ B ≈ 33.5 MB; ~67 MB allocated in total.

### Open questions

- Would `u64::isqrt` (or estimating `k` from the previous level) speed up `password_runs` further?
  There are now 15 square roots, so the gain would be small.
- On long passwords (10,000 letters) it is ~12 ns per letter. Where exactly that time goes (low
  levels with short blocks?) we did not profile.

### Result

On our input: the accepted password, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Simplification (2026-12-08)

Code clean-up without changing the answers (`tests/answers.rs`: 16/16). Criterion against a baseline
saved the same day (median, µs, nothing else running).

- `extend_naive` and `extend_prealloc` share the loop `extend_from`; `part_one_naive` is
  `part_one_with(input, extend_naive)`; `block(q) -> (k, j)` is shared by `letter_at` and
  `fill_runs`. The tests use `rng.below(26)`.
- Measured alternately (old / new, ns): `part_one` 402 / 403 / 400 / 402, `part_two`
  345 / 340 / 335 / 340: within noise.
