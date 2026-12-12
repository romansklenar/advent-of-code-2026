# Day 5: Rhythmic Factory

Solution: [`src/bin/05.rs`](../src/bin/05.rs) · benchmark: [`benches/day05.rs`](../benches/day05.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Part 1

**Task:** a microwave display starts at `0`. The input is a row of buttons, each of which performs
one operation on the number on the display:

- `[A]` appends the digits A at the end (a display showing `0` is overwritten with A);
- `[*A]` multiplies, `[/A]` does integer division (rounding down);
- `[A->B]` replaces every occurrence of A with B in the decimal representation (even `0` has the
  digit 0, so `[0->8]` turns zero into 8; `10` with `[1->0]` becomes “00”, i.e. 0);
- `[oct]` rewrites the number as its octal representation, read as a decimal number (123 → 173);
- `[bksp]` deletes the last digit (a single-digit number becomes 0).

We look for the sum of all **distinct** numbers that can be obtained with at most three presses.

Our input: 9 buttons (one `[A->B]` with a zero, no multi-digit patterns). Without merging
duplicates there would be 1 + 9 + 81 + 729 = 820 values, but only **94** are distinct and the
largest is 999. Level by level, 3, 15 and 75 new values are added (many buttons change nothing on
zero).

### Algorithm

Breadth-first search (BFS) by levels: `frontier` holds the values newly discovered in the previous
level, we try pressing every button on each of them and add each result not seen yet to the next
level. Values we have already seen are not expanded again (*pruning*): whatever can be obtained
from them, we have already obtained earlier or equally early.

Final version (`part_one` → `parse_ops` + `sum_reachable`):

1. **Parsing** straight into the enum `Op` (without an intermediate step via strings): `[A]`
   remembers the number A and `10^length(A)`, so appending is `value · 10^length + A` (this also
   keeps leading zeros, e.g. `3` and `[05]` → 305). `[/0]` never produces anything, the parser
   omits it. The parser fails only on an unknown or malformed button, never because of the size of
   a number (see the rule below).
2. **A press** (`apply`) is pure arithmetic on `u64` with overflow checks (`checked_*`):
   - `[oct]` (`octal_as_decimal`): takes 3 bits at a time (`value & 7`, `value >> 3`) and composes
     the digits with place values 1, 10, 100, …;
   - `[A->B]` (`replace_digits_general`): the digits of the number go into an array on the stack
     (`[u8; 20]`), it walks them from the left like `str::replace` (non-overlapping occurrences)
     and composes the result directly. Single-digit patterns are already turned by the parser into
     `Op::ReplaceDigit` with the fast path `replace_digit` (see part 2).
3. **Set of seen values** (`Seen`): a bitmap for values below 4,096 (512 B, one bit operation)
   and a hash set with a simple Fx hasher for larger values.
4. The sum is computed on the fly when a value is first discovered; two level buffers alternate
   (`mem::swap`) and the next level reserves `frontier.len() × number of buttons` slots in advance.

**Complexity:** O(P · H · T · c), where P = number of presses (3), H = number of distinct values
(94), T = number of buttons (9) and c = number of digits (`[oct]`, `[A->B]`); for us 171 presses
instead of 819 without pruning. Memory O(H) + a 512 B bitmap.

### Optimisations and why

Criterion times (median, µs) on the real input, **measured under load** (another 4 agents were
running in parallel, load average ~4–7). The absolute numbers are therefore noisy; we always
compared steps within a single criterion run (the run was repeated twice with the same ordering).
Each row changes **one thing** compared to the previous one; rows 0–6 measure only the search,
without parsing.

| Step | time (µs) | What changed |
|---|---|---|
| 0. naive (`reachable`) | 9.19 | `format!`/`to_string`/`parse` on `u128`, std `HashSet` (SipHash) |
| 1. arithmetic instead of strings | 5.98 | presses without allocations, still `u128` + SipHash |
| 2. `u64` instead of `u128` | 5.08 | `checked_*` on `u64` |
| 3. Fx hasher instead of SipHash | 2.65 | one rotation, xor and multiplication per value |
| 4. shared buffers + running sum | 2.57 | no new `Vec` per level, no pass over the set at the end |
| 4b. (detour) hash set pre-allocated to 256 | 1.76 | no table reallocations |
| 5. bitmap + Fx for large values | 1.28 | small values without hashing (instead of 4/4b) |
| 6. **final:** `reserve` for the next level | **1.03** | one allocation per level instead of gradual growth |

Parsing (ns): `parse_buttons` (naive, a `String` in every button) 355 · via `Button` and then to
`Op` 550 · directly into `Op` 326–402 (different run) · directly into `Op` with
`Vec::with_capacity` **247**.

**Whole `part_one`: 10.3 µs → 1.33 µs (≈ 7.8×).** `cargo time 5`: 1.4 µs; a single cold run of
`cargo solve 5 --release`: 18.8 µs.

Why, and what we learnt:
- **Strings (step 1, −35 %)**: every `format!`, `to_string` and `replace` allocates on the heap
  (DHAT: 131 of the 157 allocations of the naive version are exactly these short strings) and
  `parse` has to walk the string again. Arithmetic works only in registers.
- **`u64` instead of `u128` (step 2, −15 %)**: the processor has 64-bit registers, a `u128` is
  made of two, and above all `u128` division (`/ 10`, `% 10` in `[bksp]` and when splitting into
  digits) is a call to a library function (`__udivti3`), not a single instruction. *That this is
  the main cause is a hypothesis; we did not check the machine code.*
- **Hasher (step 3, −48 %)**: the most significant step. Rust's default `HashSet` uses SipHash,
  which is designed so that an attacker cannot feed it keys with the same hash (HashDoS). We do
  not need that for our own numbers; Fx hash (from the `rustc` compiler) is a few instructions. We
  did not add an external crate (`rustc-hash`, `ahash`); the Fx hasher is a few lines in the
  library (`src/fx.rs`, `advent_of_code::fx::FxHashSet`), shared with day 7. When it moved into
  the library it got the constant from day 7 (`0xf135…`, previously `0x517c…`) and `#[inline]`;
  the time did not change (see “Shared code” below). (Since 2026-12-13 `src/fx.rs` only re-exports the `rustc-hash` crate; see `docs/lessons.md`, section 6.)
- **Pre-allocation (4b, 6)**: both the hash set table and a `Vec` allocate new space and copy when
  they grow. A hash set pre-allocated to 256 elements saved ~0.8 µs; `reserve` for the next level
  (upper bound = level size × number of buttons) ~0.25 µs and 6 allocations.
- **Bitmap (step 5)**: the values are small (max 999), so “have I seen x?” is one bit in an array
  of `u64`: `small[x / 64] & (1 << x % 64)`. No hash, no comparisons. Large values (≥ 4,096) go
  into the Fx set, so the solution works in general; on our input the Fx set is never used (and
  allocates nothing). The threshold 4,096 is tuned to this input.
- **Parser**: buttons go straight to `Op` without an intermediate `String`.
  `Vec::with_capacity(length/4 + 1)` is a safe upper bound (every button has at least 3 characters
  + a separator), so the vector never reallocates.

### Rejected attempts

| Attempt | time (µs) | Why not |
|---|---|---|
| no pruning: all 820 values, then `sort_unstable` + `dedup` | 8.54 | 819 presses instead of 171 + sorting; pruning matters more than a fast set |
| `Vec` with linear search (`contains`) | 2.21 | 94 values are searched linearly quickly (beats Fx without pre-allocation, 2.57), but the bitmap is faster |
| bitmap for values below 2^16 (8 kB) | 1.43 vs. 1.38 | difference within noise; we chose the smaller 2^12 (512 B), less memory to zero |

### Large numbers: one rule for both parts and both versions

The puzzle does not address overflow; (after the code review) we chose a single rule, the same as
“does not fit on the display” in part 2: **a press whose exact result is larger than `u64::MAX`
does nothing** (the value does not change). The naive version computes in `u128`, but applies the
same `u64` limit directly in `press`, so the tests comparing the two versions make sense.
Consequences:
- `part_one` returns `None` only when the **sum** does not fit into `u64` (the naive version does
  the same via `u64::try_from`); a single large value does not cancel the answer.
- Parsing never fails because of the size of a number (`IntErrorKind::PosOverflow` is
  distinguished):
  - `[A]` with 20+ digits gives, on a display showing 0, the value A without leading zeros if it
    fits, otherwise nothing; on a non-zero display it never fits (`append_long`:
    `scale = u64::MAX`; a button that never does anything is omitted by the parser);
  - `[*A]` with A > `u64::MAX` gives zero on 0 and does not fit anywhere else, so it changes
    nothing and the parser omits it (the naive parser stores A above `u128::MAX` as `u128::MAX`,
    the result is the same);
  - `[/A]` with A > `u64::MAX` always gives 0, so the optimised parser turns it into `[*0]`;
  - `[/0]` does nothing: the naive `press` returns `None` (`checked_div`), the optimised parser
    omits the button. The two versions agree.
- Examples from the review: `[00000000000000000001] [*99999999999999999999]` gives `1` in part 2
  (and part 1); `[1] [1->` + 41 ones + `]` gives `1 + 11 + 111` in part 1 in both versions
  (previously the optimised one returned `None`). On our input (largest value 999) nothing changes.

### Tests

`cargo test --bin 05` (11 tests for part 1; 17 in total with part 2, see below):
- `test_part_one`: the example from the puzzle (`4268`) for both versions;
- `test_reachable_example_values`: all 22 values of the example (naive BFS);
- `test_optimised_matches_naive_on_random_buttons`: 500 random sets of 1–8 buttons out of 30
  (all kinds, multi-digit patterns, leading zeros, `[/0]`, a divisor above `u64::MAX`, numbers
  above `u64::MAX` and `u128::MAX`), plus all 30 at once with 3 and 4 presses (4 presses give
  values above 4,096, so the Fx set is tested too). The random numbers come from the shared mini
  xorshift generator in the library (`advent_of_code::rng::XorShift`), without the `rand` crate;
- `test_apply_matches_press`: every button on the values 0–2,999 and near `u64::MAX` gives the
  same as the string version `press`; a button that the parser omits must not change anything;
- `test_numbers_too_large_for_u64`: the rule for large numbers above (`[A]` with 20+ digits
  including 40+ leading zeros, `[*A]` and `[/A]` above `u64::MAX` and `u128::MAX`), both examples
  from the review and rejection of `[*]`, `[*x]`, `[/]`, `[/1x]`;
- `test_replace_digits_matches_string_replace`: against `to_string().replace().parse()` for
  11 × 11 patterns (`0`, `00`, `007`, `45`, …) and the values 0–1,999 and near `u64::MAX`;
- `test_octal_as_decimal_matches_format`: against `format!("{:o}")` for 0–99,999, powers of two
  and boundary cases (19 octal sevens still fit, 20 do not);
- `test_edge_cases_from_statement`: `[0->8]` on 0, `[1->0]` on 10, `[05]`, `[bksp]` on 0, a `u64`
  overflow on a press = nothing (both versions), an overflow of the sum → `None`;
- `test_seen_bitmap_and_hash_set`: inserting below, at and above the threshold;
- `test_press_examples_from_statement`, `test_parse_rejects_unknown_buttons` (both versions of the
  parser).

### Benchmark and profiling

- `cargo bench --bench day05`: `part_one_naive`, `part_one`, both parsers and the same search
  (`sum_reachable_with`) with three sets: `search_siphash` 4.78 µs, `search_fxhash` 2.30 µs,
  `search_bitmap` 1.03 µs (last run, under load). Before measuring it checks that all variants give
  the same result as the naive version. The intermediate steps 1, 2 and 4b from the table above did
  not stay in the code (they were only for measuring).
- `cargo solve 5 --dhat` (report `dhat-heap-05-part1.json`):

| version | total | allocations | peak (t-gmax) |
|---|---|---|---|
| naive | 10,810 B | 157 | 5,334 B in 11 blocks |
| optimised without `reserve` | 3,388 B | 16 | 2,292 B in 8 blocks |
| **final** | **2,516 B** | **10** | 2,436 B in 8 blocks |

Where the allocations come from:
- **naive:** growth of the level `Vec` 4,544 B / 10, growth of the `HashSet<u128>` table
  4,332 B / 6, `Vec<Button>` 1,344 B / 3, and short strings on presses: appending 36, replacing 76
  (`to_string` + `replace`), octal 19, plus 6 `String`s in the buttons;
- **final:** `Vec<Op>` 624 B (13 slots × 48 B, `Op` is large because of the two `Vec`s in
  `Replace`), the bitmap 512 B, 4 × 1 B digits of the `[A->B]` patterns, and 4 level buffers
  8 + 72 + 216 + 1,080 B (`reserve` of 1, 9, 27 and 135 slots). The Fx set does not allocate at
  all.

The peak of the final version is slightly higher than without `reserve`, because we reserve the
upper bound (135 slots) instead of the actual 75.

### Open questions

- ~~`Op::Replace` holds the digits in two `Vec<u8>` (4 small allocations and 48 B per `Op`).~~
  Resolved by the simplification on 2026-12-08: single-digit `[A->B]` (all of those in our input)
  are `Op::ReplaceDigit(u8, u8)` without allocation; `parse_ops` sped up from 238 to 170 ns (see
  “Simplification” at the end).
- We explain steps 1 and 2 by the cost of allocations and of `u128` division; we checked neither
  the generated machine code nor a per-instruction profile.
- The numbers were measured under parallel load; the lead agent will re-measure them sequentially.

### Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Sequential re-measurement

The tables above were produced under load (five agents were measuring concurrently). On 2026-12-08
we ran all benchmarks (`cargo bench --bench dayNN`, days 1–8) again sequentially, one after another
(load average ≈ 2.5–4.5). Criterion median:

| Measurement | Time |
|---|---|
| `part_one_naive` | 9.46 µs |
| `part_one` | **1.26 µs** |
| `parse_buttons` / `parse_ops` | 348 ns / 235 ns |
| search: SipHash / Fx / bitmap | 4.70 / 2.29 / 1.02 µs |

The conclusions from the tables above hold; the absolute numbers differ only by a few per cent.

### After simplification (2026-12-08)

All eight benchmarks again, sequentially, one after another, with nothing else running (load
average ≈ 2.8–3.6), this time **after simplifying the code** (see “Simplification” at the end).
Both parts, criterion median; the table above stays as history.

| Measurement | Time |
|---|---|
| `part_one_naive` / `part_one` | 9.75 µs / **0.926 µs** |
| `parse_buttons` / `parse_ops` | 343 / 168 ns |
| `part_two_naive` / `part_two` | 3,054 µs / **310.9 µs** |
| part 2, search: SipHash / Fx / `Seen` / bitmap | 1,244 / 550 / 431 / 309 µs |

## Part 2

**Task:** the same buttons, but there can be any number of presses. The display has only **four
digits**: a button after which the number would be larger than 9,999 does nothing (the display
stays). We look for the sum of all distinct numbers that can be obtained at all.

Key observation: there are only 10,000 possible display states (0–9,999). So the task is
**reachability in a graph** with 10,000 vertices, where each vertex has an edge for every button.
The number of presses no longer matters; it is enough to visit everything that can be reached.

Our input: of the 10,000 values, **8,652** are reachable, the farthest needs 12 presses, and 4,586
of them are ≥ 4,096 (this matters for the `Seen` set from part 1, see below).

**Overflow:** the warning from part 1 (`u64`) does not apply here. Every stored value is ≤ 9,999
and the sum is at most 0 + 1 + … + 9,999 = 49,995,000, so `Option<u64>` is enough with a huge
margin. When `apply` returns `None` (the result does not fit into `u64`), it is simply another
“the button does nothing”: whatever does not fit into `u64` is certainly larger than 9,999. Since
the fix after the code review, part 1 does the same (by skipping), see “Large numbers” above.

### Algorithm

- **Naive** (`part_two_naive` → `reachable_bounded`): BFS by levels as in part 1 (string-based
  `press` on `u128`, std `HashSet`), only without a limit on presses: it runs while new values
  appear, and discards results above 9,999 (`press(..).filter(|&v| v <= max)`).
- **Optimised** (`part_two` → `parse_ops` + `sum_reachable_bounded`):
  1. a press is the arithmetic `apply` from part 1 (on `u64`);
  2. instead of BFS by levels, **DFS with a stack** (`Vec` + `pop`): the visiting order does not
     matter, we only care *which* numbers are reachable, so one `Vec` is enough instead of two
     levels;
  3. the set of seen values is a **bitmap for exactly 10,000 values** (157 × `u64` = 1,256 B);
  4. the stack has a capacity of 10,000 in advance (each value gets onto it at most once, so it
     never reallocates);
  5. `[A->B]` with single-digit A and B (both such buttons in our input) has a **fast path**
     `replace_digit`: it takes the digits from the right via `% 10` and `/ 10` and composes the
     result directly, without a digit array and without pattern matching. General patterns still
     go through `replace_digits_general` (the original code from part 1).

**Complexity:** O(V · T · c), where V ≤ 10,000 is the number of reachable values (8,652 for us),
T the number of buttons (9) and c ≤ 4 the number of digits. That is ~78,000 presses. Memory O(V):
a 1.25 kB bitmap and an 80 kB stack.

### Optimisations and why

Criterion, median, real input. **Note:** measured under load (other agents are running in
parallel, load average 5–15). It only makes sense to compare rows from the same run; all rows 0–5
are from the same (last) run, only the “before the fast path” numbers below come from earlier runs.
The lead agent will re-measure the benchmarks sequentially.

| Step | time | What changed |
|---|---|---|
| 0. naive `part_two_naive` | 3.24 ms | strings + `u128` + SipHash, BFS by levels |
| 1. `apply` + DFS + std `HashSet` (SipHash) | 1.21 ms | arithmetic instead of strings, a single stack |
| 2. Fx hasher instead of SipHash | 586 µs | cheaper hash |
| 3. `Seen` from part 1 (bitmap < 4,096 + Fx) | 478 µs | half of the values without hashing |
| 4. bitmap over all 10,000 values | 348 µs | no hashing at all |
| 5. **final** `part_two` (including parsing) | **344 µs** | same as 4 + `parse_ops` (~0.25 µs) |

The fast path for `[A->B]` (step 5 of the algorithm), measured in **one** run as a single button on
all values 0–9,999 (`apply_all_values/*` vs. `replace_general_all_values/*`):

| button `[A->B]` | general version | fast path |
|---|---|---|
| first | 218 µs | 50 µs |
| second | 226 µs | 50 µs |

The whole `part_two` before the fast path was introduced: 688 µs, after it 504 µs (two different
runs, load ~15 and ~12, so only indicative); in the last run (load ~5–10) 344 µs. **In total
≈ 9.4× faster than the naive version** (3.24 ms → 344 µs, same run). `cargo time 5`: 358 µs; a
single cold `cargo solve 5 --release`: 392 µs.

Why:
- **Strings (step 1):** the naive version allocates on almost every press (DHAT below: ~60,000
  short strings). Arithmetic runs in registers.
- **Hash set → bitmap (steps 2–4):** there are few values and they are small, so “have I seen x?”
  is one bit. SipHash is the most expensive (attack-resistant, pointless here), Fx is cheaper but
  still hashes and probes a table. The `Seen` from part 1 has a bitmap only up to 4,096 (a
  threshold tuned to part 1, where the largest value was 999), so 4,586 of the 8,652 values go into
  the Fx set anyway. Hence a dedicated bitmap covering exactly the display range; we did not change
  `Seen` because of part 1.
- **Fast path `[A->B]` (4.4×):** a per-button profile showed that the two `[A->B]` buttons together
  cost ~440 µs for 10,000 values, i.e. more than all seven other buttons (each 19–24 µs). The
  general version fills a digit array, then compares a slice (`starts_with`) at every position and
  composes the result. For a single digit, one pass of `% 10` / `/ 10` is enough (*hypothesis:*
  the compiler replaces division by the constant 10 with multiplication; we did not check the
  machine code). The fast path also applies to part 1 (today the parser already chooses it:
  single-digit `[A->B]` becomes `Op::ReplaceDigit`), and the answer to part 1 does not change (the
  tests compare it with the general version and with `str::replace`). In the same run: `part_one`
  1.05 µs, `search_bitmap` 0.81 µs (in the sequential re-measurement above, still without the fast
  path, 1.26 and 1.02 µs; a different run, only indicative).
- *Hypothesis:* the rest of the time (~130 µs of 344 µs) goes to the search itself (bitmap, stack,
  unpredictable branches), because the sum of the costs of the individual buttons scaled to 8,652
  values gives ~215 µs. Not verified with a per-instruction profiler.

### Rejected attempts

| Attempt | time | Why not |
|---|---|---|
| std `HashSet` (SipHash) | 1.21 ms | 3.5× slower than the bitmap |
| `FxHashSet` | 586 µs | 1.7× slower than the bitmap; hashes and allocates a table |
| `Seen` from part 1 (bitmap < 4,096 + Fx) | 478 µs | more than half of the values are above the threshold; we did not change the threshold so as not to change part 1 |
| general `replace_digits_general` for single-digit patterns | 218–226 µs / 10,000 presses | 4.4× slower than the fast path |

Not measured (open): BFS by levels instead of DFS, and a smaller stack capacity (see DHAT).

### Differences from the naive version

None. The earlier difference in the parser (the optimised parser rejected `[A]` with 20+ digits or
`[*A]` above `u64::MAX`, and `part_two` returned `None`) was removed by the rule for large numbers
above: now both versions handle such a button the same way.

### Tests

`cargo test --bin 05`: 17 tests, of which for part 2:
- `test_part_two`: the example from the puzzle (the same buttons as in part 1) for both versions;
- `test_part_two_display_limit_from_statement`: doubling 4,096 → 8,192 → nothing; `[1] [*2]`
  against a set computed by simple enumeration directly in the test;
- `test_part_two_edge_cases`: buttons that produce nothing from 0 (`[bksp]`, `[*5] [/3]`,
  `[/0] [0->0]`), all ten digits (all of 0–9,999 are reachable), buttons larger than the display
  (`[12345]`, `[*10^14]`, value from an independent Python script), a `u64` overflow inside
  `apply` (= does nothing) and `[A]` with 21 digits (neither version ever presses it);
- `test_part_two_optimised_matches_naive_on_random_buttons`: 200 random sets of 1–6 buttons out of
  30 (the same `POOL` as in part 1) and all 30 at once;
- `test_part_two_bounded_search_with_other_bounds`: other display limits (0, 1, 9, 63, 64, 99,
  999, 4,095, 4,096, 12,345), guards the edges of the bitmap;
- `test_replace_digit_fast_path_matches_general`: the fast path against the general version for
  all 100 digit pairs on 0–99,999 and on the 1,000 largest `u64` values (overflow).
  `test_replace_digits_matches_string_replace` additionally checks the general version as well.

**Independent verification:** a short Python script (outside the repository, `python3 -I`, big
integers, operations directly on strings as in the puzzle, BFS) gives 4,268 and 35,332,647 on the
example, and on the input the same values as both Rust versions in both parts.

### Benchmark and profiling

- `cargo bench --bench day05`: the group `day05_part2` measures `part_two_naive`, `part_two`, the
  same DFS with four sets (`search2_siphash`, `search2_fxhash`, `search2_seen_4096`,
  `search2_bitmap`), every button of the input on all 10,000 values (`apply_all_values/*`) and the
  general version of `[A->B]` (`replace_general_all_values/*`). Before measuring it checks that
  the naive version, `part_two` and all four sets give the same result.
- `cargo solve 5 --dhat` (report `dhat-heap-05-part2.json`):

| version | total | allocations | peak (t-gmax) |
|---|---|---|---|
| naive (temporarily wired into `part_two`) | 1,335,282 B | 60,664 | 500,502 B in 11 blocks |
| **final** | **81,884 B** | **7** | 81,884 B in 7 blocks |

Where the allocations come from:
- **naive:** growth of the `HashSet<u128>` table 557,016 B / 12, growth of the level `Vec`
  435,200 B / 79, and above all ~60,500 short strings from `format!`, `to_string` and `replace` on
  presses (~340 kB), plus `Vec<Button>` 1,344 B / 3;
- **final:** the stack 80,000 B (10,000 × `u64`, reserved in advance), the bitmap 1,256 B,
  `Vec<Op>` 624 B and 4 × 1 B digits of the two `[A->B]` buttons. No allocation during the search.

### Open questions

- The stack is oversized (80 kB for the upper bound of 10,000 values). A smaller reservation or
  `u16` instead of `u64` (values ≤ 9,999) would save memory; we did not measure the effect on time.
- The ambiguity of “more than four digits” for results with leading zeros (e.g. `[A]` with
  A = `0005`): we take the numeric value > 9,999. Neither our input nor the example has a
  multi-digit number with a leading zero, so it has no effect on the answer.
- Division by zero (`[/0]`) is not described in the puzzle; both versions treat it as “does
  nothing” (the naive `press` returns `None`, the optimised parser omits the button).
- The share of the search itself in the time (~130 µs) is an estimate, not a measurement.

### Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Shared code and the large-number fix (code review, 2026-12-08)

- The Fx hasher moved into the library (`src/fx.rs`); days 5 and 7 share it. The xorshift
  generator for randomised tests is also in the library (`advent_of_code::rng::XorShift`), and the
  benchmark input is read by `advent_of_code::bench_input(5, None)`.
- For the rule for large numbers see “Large numbers” in part 1. In `sum_reachable_with` a press
  that does not fit is skipped (`if let Some(new) = apply(..) && insert(new)`, the same shape as in
  part 2). The first version with `let … else { continue }` was measurably slower (`part_one`
  1.03 → 1.10 µs, `search_bitmap` 0.75 → 0.83 µs); the `if let … &&` shape removed the
  difference. Both shapes do the same thing, so the cause is most likely the code layout after
  compilation (hypothesis, we did not compare the machine code).
- Criterion, the original and the new code alternately right after each other, same machine
  (2 rounds, µs):

  | Measurement | before | after |
  |---|---|---|
  | `part_one` | 1.025 / 1.034 | 1.000 / 1.002 |
  | `search_bitmap` | 0.759 / 0.746 | 0.735 / 0.741 |
  | `part_two` | 333.6 / 332.1 | 319.7 / 318.0 |
  | `search2_fxhash` | 544.9 / 544.3 | 528.1 / 534.7 |
  | `search2_bitmap` | 333.1 / 333.6 | 318.3 / 318.4 |

  Nothing got slower. The ~4 % speed-up of part 2 has no cause in the search code (`apply` and
  `sum_reachable_bounded_with` are the same); most likely a different code layout after
  compilation (not verified). Fx with the new constant is ~2 % faster in `search2_fxhash`, at the
  noise limit.

## Simplification (2026-12-08)

Code clean-up without changing the answers (`tests/answers.rs`: 16/16). Criterion against a saved
baseline from the same day (median, µs, nothing else running).

- A single function `test_and_set` (bitmap) for both `Seen::insert` and the part 2 bitmap, a
  single `is_number` for both parsers.
- **Accepted:** the parser turns single-digit `[A->B]` into `Op::ReplaceDigit(u8, u8)` (no `Vec`,
  no branching on the pattern length on every press); `replace_digits` (the dispatcher) is gone,
  the general `replace_digits_general` stays for longer patterns and as a reference. `parse_ops`
  238 → 170 ns, `part_one` 0.999 → 0.919 µs (−7 %), `part_two` 322.4 → 308.6 µs (−4 %),
  `apply_all_values` for the `[A->B]` buttons 43.5 → 41.6 µs.
- **Rejected:** the part 2 stack as `Vec<u16>` instead of `Vec<u64>`. Measured alternately: `u16`
  313.7 / 314.6 µs, `u64` 308.7 µs (+2 % slower, `u16` ↔ `u64` conversions); in addition the
  function would have to reject `max` above 65,535. The stack capacity would drop from 80 kB to
  20 kB (computed from the capacity of 10,000 elements, not measured with DHAT).
