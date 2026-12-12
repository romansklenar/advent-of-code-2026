# Day 1: Dusty Shed

Solution: [`src/bin/01.rs`](../src/bin/01.rs) · benchmark: [`benches/day01.rs`](../benches/day01.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

> **Simplified on 2026-12-13:** the rejected `part_two_sorted` was removed from the code, the tests
> and the benchmark; each part now keeps one naive reference and one optimised version. Its
> measurements below stay as history. Why: `docs/lessons.md`, section 6.

## Part 1

**Task:** the input is a list of integer IDs, one per line. Find the three most frequent IDs and
return their product. On the example from the puzzle: 57 (6×), 43 (5×), 76 (4×) → `186276`.

### Algorithm

1. **Parsing** (`parse_ids`): one pass over the bytes of the input. Digits are accumulated into a
   number (`n = n * 10 + digit`, with an overflow check); the end of a line stores the number.
   Spaces and tabs around the number are tolerated; anything else (a letter, a second number on
   the line) returns `None`.
2. **Counting occurrences:**
   - IDs below `DENSE_LIMIT` (65,536): an array `counts[id] += 1`, index = ID.
   - Larger IDs: a hash map (`FxHashMap<u64, u32>`, std `HashMap` until 2026-12-08); the resulting
     pairs are sorted by ID.
3. **Picking the three most frequent** (`top_three`): one pass with three "slots" sorted by count.
   A new candidate pushes out the third slot and bubbles up (at most 2 swaps). On equal counts the
   smaller ID wins, because the pairs come in ascending ID order and a slot is overwritten only on
   a *strictly* higher count.
4. **Product** with `checked_mul`; a `u64` overflow ends in a panic with a message, not a silent
   `None`.

**Complexity:** O(n + m), where n = number of lines and m = largest ID (array), or O(n + k log k)
for k distinct IDs in the `HashMap` branch. Memory O(n + m).

### Optimisations and why

Measured with `cargo time 1` on the real input (2,018 lines, IDs 100–998):

| Version | Time | What changed |
|---|---|---|
| 1. first version | 59.5 µs | `lines()` + `str::parse` + `HashMap` + sorting all pairs |
| 2. array + selection without sorting | **17.1 µs** | manual byte-by-byte parsing, `counts` as an array, `top_three` |
| 3. attempt: `lines()` + `trim` + `parse` | 38–44 µs | stricter input, but slower → rejected |
| 4. final | **17.1 µs** | strict single-pass byte parser |

Why it helped:
- **`HashMap` → array:** hashing (SipHash) and random memory access cost more than a direct
  `counts[id]`. The IDs are small; the array has ~1,000 elements and fits into the L1 cache.
- **No sorting:** we only need the top three, so one O(m) pass instead of an O(m log m) sort.
- **Manual parsing:** `lines()` searches for line ends, `trim` handles Unicode whitespace and
  `str::parse` checks signs and errors in general. A single pass over the bytes does only what is
  needed.
- **Why the `HashMap` branch stayed:** the puzzle does not guarantee that the IDs are small. A huge
  ID would mean a huge array, so above `DENSE_LIMIT` the general path is used.

### Tests

`cargo test --bin 01`. The part 1 tests run for both versions, `part_one` and `part_one_naive`
(the first straightforward version, added after code review: a `HashMap` of counts, sorting by
count descending and then by ID ascending, product of the first three; it reads lines as strictly
as `parse_ids`, so it also rejects `+5`, which `str::parse` would accept):
- `test_part_one`: the example from the puzzle → `186276`;
- `test_part_one_sparse_ids`: large IDs (the `HashMap` branch) and a tie for third place → the
  smaller ID wins;
- `test_part_one_needs_three_ids`: fewer than three distinct IDs, a letter, two numbers on a line,
  `+5`, empty input → `None`; spaces, tabs, `\r\n` and empty lines pass;
- `test_optimised_matches_naive_on_generated_inputs` (see part 2) also compares `part_one` with
  `part_one_naive`.

### Benchmark and profiling

- `cargo bench --bench day01` (criterion): `parse_ids` 12.6 µs, `part_one` 17.5 µs. Roughly ¾ of
  the time goes to parsing; the counting itself is cheap. Since the code review it also measures
  `part_one_naive` and, before measuring, checks that it gives the same result as `part_one`:
  73.1 µs vs. 14.6 µs (2026-12-08, ~5×; this matches the row "1. first version" in the table, even
  though this naive version is a reconstruction, not the original code).
- `cargo solve 1 --dhat`: 20,140 B in 2 allocations, 0 B at the end (nothing leaks):
  the ID vector (2,018 × 8 B = 16,144 B) + the count array (999 × 4 B = 3,996 B).
  The report for this part is in `dhat-heap-01-part1.json` (viewer: https://nnethercote.github.io/dh_view/dh_view.html).

### Open questions

- The puzzle does not say what happens on a tie for third place. On our input there was no tie
  (7, 6, 6, then 5). If there were, we pick the smaller ID.

## Sequential re-measurement

On 2026-12-08 we ran all benchmarks (`cargo bench --bench dayNN`, days 1–8) sequentially, one
after another (load average ≈ 2.5–4.5). Criterion median:

| Measurement | Time |
|---|---|
| `parse_ids` | 12.54 µs |
| `part_one` | **17.20 µs** |

The conclusions from the tables above hold; the absolute numbers differ only by a few percent.

### After simplification (2026-12-08)

All eight benchmarks again, sequentially, one after another, with nothing else running (load
average ≈ 2.8–3.6), this time **after simplifying the code** (see "Simplification" at the end).
Both parts, criterion median; the table above stays as history.

| Measurement | Time |
|---|---|
| `part_one_naive` / `part_one` | 73.13 µs / **14.56 µs** |
| `part_two_naive` / `part_two_sorted` / `part_two` | 68.32 / 28.01 / **14.60 µs** |
| `parse_ids` | 12.50 µs |

## Part 2

**Task:** the same list of IDs, this time find the three *least* frequent IDs (of those that
actually appear in the list) and return their product. On the example from the puzzle: 55 (1×),
45 (2×), 78 (3×) → `193050`.

Our input: 500 distinct IDs. The least frequent are 208 and 527 (1× each) and 103 (2×); the next
IDs already have 3 occurrences. So there was no tie at the third-place boundary and the result does
not depend on how ties are resolved.

### Algorithm

Part 2 shares parsing and counting with part 1; only the selection differs:

1. **Parsing:** the same `parse_ids` as in part 1.
2. **Counting** (`count_ids`, now shared by both parts): an array `counts[id]` for IDs below
   `DENSE_LIMIT`, otherwise a `HashMap` and sorting of the pairs. The function returns an iterator
   of `(id, count)` pairs in ascending ID order and **skips IDs with count 0**. This is essential
   for part 2: the `counts` array has many indices (e.g. 0–99) that are not in the input, and with
   a count of 0 they would otherwise "win" as the least frequent.
3. **Picking the three least frequent** (`bottom_three`): the mirror of `top_three`. Since the
   simplification (2026-12-08) it is simply `top_three` over "mirrored" counts `u32::MAX − count`:
   a smaller count gets a larger value and wins. A new candidate enters only with a *strictly*
   better value, so on equal counts the smaller ID wins, just as in part 1.
4. **Product** (`product`, shared): `checked_mul`; an overflow ends in a panic.

Fewer than three distinct IDs → `None` (as in part 1).

**Complexity:** the same as in part 1, O(n + m) for the array (n = number of lines, m = largest
ID), O(n + k log k) for the `HashMap` branch (k distinct IDs). Memory O(n + m).

**Change in part 1:** counting moved from `part_one` into `count_ids` and the product into
`product`, so that both parts share them. The behaviour is the same (the part 1 tests pass, the
answer did not change) and DHAT shows the same allocations as before (20,140 B in
2 blocks).

### Optimisations and why

All three versions are in the code (`pub`); the tests and the benchmark check that they give the
same result.

| Version | Function | What it does |
|---|---|---|
| 1. naive | `part_two_naive` | `lines()` + `trim` + `str::parse` + `HashMap` + sorting all pairs by (count, ID) |
| 2. rejected attempt | `part_two_sorted` | `parse_ids`, sorting all IDs, counting runs of equal values (`chunk_by`), `bottom_three` |
| 3. **final** | `part_two` | `parse_ids` + count array (`count_ids`) + `bottom_three` |

**Measurements (criterion, real input).** Caution: measured on 2026-12-08 while seven other agents
were running, load average 9–33 (heavily loaded machine). Medians of the same function varied
between runs by up to 2.7×. We therefore give the range of medians from eight runs and, separately,
the last two runs, which were the quietest (load ≈ 9, narrow intervals). The order
naive > sorting > final held in seven runs out of eight; once (load ≈ 17) the final version came out slower than
the sorting one, with non-overlapping intervals, which we attribute to the load. So no single run
is fully reliable.

| Version | Last 2 runs (load ≈ 9) | Range of medians (8 runs) | Ratio to final (last 2 runs) |
|---|---|---|---|
| `part_two_naive` | 73.4 / 70.4 µs | 70–160 µs | ≈ 4.6× |
| `part_two_sorted` | 29.0 / 28.8 µs | 28–77 µs | ≈ 1.9× |
| `part_two` | **15.2 / 15.9 µs** | 15–36 µs | 1× |

Across all runs the naive/final ratio ranged roughly between 2.7× and 9.6×. For reference: before
the change (load ≈ 4) `parse_ids` came out at 12.6 µs and `part_one` at 17.3 µs. `cargo time 1`
(release, more samples) gave 16.2 µs for both parts. Reliable numbers will come from the
sequential re-measurement.

Why (the explanations are **hypotheses**; we did not measure the individual steps separately):
- **Naive → final (≈ 4–5×):** the same reasons as in part 1. `lines()` + `str::parse` do extra
  general-purpose work and `HashMap` hashes every ID (SipHash), whereas `counts[id] += 1` is one
  addition in an array that fits into the L1 cache. On top of that, sorting 500 pairs is replaced
  by one pass with three slots. Part of the naive version's time probably also goes to gradually
  growing the `HashMap` (reallocation and rehashing), because we insert into it without
  `with_capacity`.
- **Why sorting was rejected (`part_two_sorted`):** the idea was to save the count array, because
  after sorting equal IDs lie next to each other and the counts are the run lengths. Sorting 2,018
  numbers is O(n log n), however, whereas the count array is O(n + m) with m ≈ 1,000. Parsing is
  the same in both versions, so we attribute the difference of ≈ 13–14 µs to sorting (we did not
  measure the sorting on its own). Sorting would only pay off if the IDs were huge and the array
  unusable; for that we already have the `HashMap` branch.
- **Shared `count_ids` with a `zip(...).chain(...).filter(...)` iterator:** both branches (array /
  `HashMap`) return the same iterator type without needing `Box<dyn Iterator>` (allocation and
  dynamic dispatch). An empty `Vec` does not allocate, so the unused branch costs nothing.
  *Hypothesis:* `filter` and `chain` add one extra condition per element, which is negligible for
  ~1,000 elements. The load on the machine did not allow us to measure the difference in
  `part_one` before/after the change reliably (17.3 µs before at load ≈ 4, 14.7–23 µs after at
  load 17–33).

### Tests

`cargo test --bin 01` (7 tests, 4 of them for part 2). The part 2 tests run for both versions (until
2026-12-13 also for `part_two_sorted`):
- `test_part_two`: the example from the puzzle → `193050` (it also checks that IDs with count 0 are
  not counted);
- `test_part_two_ties_and_small_inputs`: exactly three distinct IDs; a tie for third place → the
  smaller ID; large IDs (the `HashMap` branch) with a three-way tie; fewer than three distinct IDs
  and empty input → `None`;
- `test_part_two_rejects_bad_input`: a letter, two numbers on a line → `None` (only for the final
  version; the naive `str::parse` is more lenient in some ways, e.g. it accepts `+5`);
- `test_optimised_matches_naive_on_generated_inputs`: 300 pseudo-random inputs (our own LCG,
  without the `rand` crate): a small ID range (many ties), the range 100–999 like the real input,
  and IDs around `DENSE_LIMIT` (both branches). The final and the "sorting" version must agree
  with the naive one (and since the code review also `part_one` with `part_one_naive`).

### Benchmark and profiling

- `cargo bench --bench day01`: before measuring it checks that `part_two` and `part_two_naive`
  give the same result on the input, then it measures `parse_ids` and both versions of each part. For the results see the table above.
- `cargo solve 1 --dhat`: part 2 allocates 20,140 B in 2 blocks, 0 B at the end. This is the same
  as in part 1: the ID vector 2,018 × 8 B = 16,144 B (capacity `input.len() / 4`) + the count array
  999 × 4 B = 3,996 B. Picking the three least frequent allocates nothing. Report:
  `dhat-heap-01-part2.json`.

### Open questions

- The puzzle does not say what happens on a tie at the third-place boundary. We pick the smaller ID
  (as in part 1); on our input there was no tie (1, 1, 2, then 3).
- The puzzle does not explicitly say that only IDs from the list count. We take it as a given,
  otherwise the task would make no sense (there are infinitely many IDs with 0 occurrences) and the
  example would not work out.

### Result

On our input: the accepted answer (kept in the gitignored `data/answers.txt`), accepted on adventofcode.com on 2026-12-08. Verified
in two ways: the naive and the final version (and the sorting attempt) give the same result, and an
independent Python script (`collections.Counter`, sorting by (count, ID)) also gave the same answer
and `193050` on the example.

## Simplification (2026-12-08)

Code clean-up without changing the answers (`tests/answers.rs`: 16/16). Criterion against a baseline
saved the same day (median, µs, nothing else running).

- `bottom_three` is now `top_three` over the counts `u32::MAX − count` (the same tie rule, less
  code). The branch for large IDs uses `FxHashMap` instead of std `HashMap`. The random-input test
  uses the shared `advent_of_code::rng::XorShift` instead of its own LCG.
- `part_one` 14.64 → 14.68, `part_two` 14.70 → 14.73 (within noise; the real input goes through the
  array, not the map).
- Not tried: merging parsing and counting into a single loop (an optional item; parsing is 12.5 of
  the 14.7 µs, but that would not be a simplification).
