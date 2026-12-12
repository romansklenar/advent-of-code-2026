# Day 4: Perilous Pier

Solution: [`src/bin/04.rs`](../src/bin/04.rs) · benchmark: [`benches/day04.rs`](../benches/day04.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Part 1

**Task:** every line is a barcode made of the colours `r o y g b v` and unreadable spots `?`.
A printer gets a short list of colours and repeats it over and over until the code has the
required length. We look for the shortest such list: the smallest **period** `p` with which the
code can be printed. A spot with `?` can have any colour. The result is the sum of the periods over
all lines. Examples from the puzzle: `rgbrgbrgbr` → 3, `?rv` → 2, `???` → 1, the sum of all six
examples is `16`.

Our input: 4,038 lines of 2 to 8 characters (each length roughly equally often), 24,038 bytes.
Most characters are `?`: 2,086 lines (52 %) have at most one known colour, and those have period 1.

### Formulation

A period `p` works if and only if every residue class `i mod p` (positions `i, i+p, i+2p, …`) has
at most one known colour. Two positions are in the same class if and only if their distance is a
**multiple** of `p`. Therefore:

- **Bad shift** `k`: there are positions `i` and `i + k` with two *different* known colours.
- `p` works if and only if no multiple of `p` (`p, 2p, 3p, …` smaller than the length) is a bad
  shift.
- `p = length` always works (it has no multiple inside the code), so the answer is at most the
  length.

Beware of a trap: checking only the shift `p` is not enough. For `r?g`, shift 1 is fine (every
colour has a `?` next to it), but shift 2 is not (`r` vs. `g`). So period 1 does not hold, because
2 is a multiple of 1. The answer is 3. The test `test_min_period_examples` guards this.

### Algorithm (final)

1. **One pass over the bytes** (`part_one`). The table `CODE: [u8; 256]` (computed at compile
   time) classifies each byte with one read: colour → code 1–6, `?` → 0, `\n` → end of code,
   `\r` → skip, anything else → `None`. No `lines()`, no `trim` and no separate character check.
2. **Bit planes** (`Planes`): a colour code has 3 bits, so a code with ≤ 64 positions fits into
   four `u64` numbers: `known` (bit `i` = position `i` has a colour) and three planes
   `planes[0..3]` (bit `i` of plane `b` = bit `b` of the colour code at position `i`). Adding a
   position is branch-free (`push`).
3. **All bad shifts at once** (`bad_shifts`): for shift `k` we compare *all* positions at once:
   `known & (known >> k)` = both positions known, `(a ^ a >> k) | (b ^ b >> k) | (c ^ c >> k)` =
   the colours differ. If the intersection is non-zero, shift `k` is bad. The result is the mask
   `bad`.
4. **Smallest period from the mask:** if the code has at most one known colour
   (`known & (known − 1) == 0`, i.e. at most one bit set), the answer is 1 and the shifts are not
   computed at all. Otherwise, for codes of up to 8 positions `bad` has only bits 1–7, i.e. 256
   possibilities, and the table `MIN_PERIOD[bad]` (computed at compile time) gives the answer
   with one read. Otherwise we look for the first `p` with `bad & MULTIPLES[p] == 0`, where
   `MULTIPLES[p]` is the mask of the multiples of `p`.
5. Codes longer than 64 positions (there are none in our input) fall back to the naive
   `min_period_naive`.

**Why compute all shifts up front:** each shift is computed once and then only read from the mask,
even when several candidates `p` need it (shift 6 is a multiple of 1, 2, 3 and 6). Verifying that
`p = 1` holds requires *all* shifts. Lazy evaluation would only save work on codes where `p = 1`
fails early, and it would add branches; with at most 7 shifts of a few instructions each we did
not try it.

**Complexity:** the naive version is O(L²) per line (for each `p` it walks the whole code). The
final one is O(L) to build the planes + O(L) shifts of O(1) operations each (for L ≤ 64), i.e.
O(L) per line and O(n) in total. Memory: O(1), no heap allocation (only the fallback for codes
longer than 64 allocates).

### Optimisations and why

> **Measured under load:** four other agents were running in parallel (load average 3–14). The
> absolute numbers therefore fluctuate; it only makes sense to compare versions from the *same*
> criterion run. At the start (short measurement) the same code (`part_one` as a thin wrapper
> around `part_one_lines`) came out once at 63 and once at 72 µs. After that we measured with
> `--measurement-time 4` and always twice in a row: the runs agreed to within ~2 % and the wrapper
> and the original both came out at 55.7 µs. To be sure, it is worth re-measuring everything
> sequentially on an idle machine.
>
> **Different builds are not comparable:** the same function repeatedly had a different time in
> different builds, e.g. `min_period_naive` ~69 µs in the experimental build and ~49 µs in the
> final one, in every run. We do not know the cause. Hypothesis: a different layout of the code in
> memory, or different inlining decisions by the compiler when the file contains more functions.
> This is not verified. So only compare numbers from the same build.

**Experimental build** (all variants side by side in one file, one criterion run, median in µs,
real input; only the naive and the final version remain in the repository):

| Step | Whole `part_one` | What changed |
|---|---|---|
| 1. naive (`part_one_naive`) | 111.0 | `lines()` + `trim` + character check + `step_by` for each `p` (original version; since the code review it splits on `\n` and drops `\r`, see Tests) |
| 2. fast line splitting | 75.6 | `split(b'\n')` on bytes + check via the `CODE` table, period still naive |
| 3. + bit planes | 69.3 | parse into planes, `bad_shifts`, `find` over `MULTIPLES` |
| 4. + early exit + table | 66.9 | ≤ 1 known colour → 1; `MIN_PERIOD[bad]` instead of `find` |
| 5. one pass over the bytes | 50.3 | no line splitting, the planes are built on the fly; `match` on `\n`/`\r`/other |
| 6. one table for all bytes (**= final algorithm**) | 43.8 | `\n` and `\r` have their own values in `CODE` → the common case = one comparison `code <= MAX_COLOUR` |
| 7. fixed 7 shifts instead of the early exit | 40.7 | looked like an improvement, in the same build it turned out to be worse (see below) → rejected |

**Final build** (two runs in a row, median in µs):

| Function | Run 1 | Run 2 |
|---|---|---|
| `part_one_naive` | 110.3 | 110.3 |
| **`part_one`** | **43.9** | **43.8** |
| `min_period_naive` (all 4,038 codes, pre-split) | 48.8 | 48.7 |
| `Planes::parse` (all 4,038 codes) | 23.0 | 22.9 |
| `Planes::min_period` (all 4,038 codes) | 14.4 | 14.4 |

In total **≈ 2.5× faster** than the naive version. `cargo time 4` (22,000 repetitions): 44.0 µs.

**A/B test of step 7 in the same build** (two runs in a row, the results agreed to within 0.3 µs):

| Variant | Whole solution | `min_period` in isolation |
|---|---|---|
| early exit + table, via the helper function `period` (**final**) | 43.9 | 14.5 |
| fixed 7 shifts + table, computed directly in the loop | 45.6 | 16.7 |
| fixed 7 shifts + table, via `period` | 46.0–46.1 | 16.5 |
| early exit + table, computed directly in the loop (different build) | 38.6 | 14.5 |

So step 7 is ~2 µs (~4 %) *worse*, both overall and in isolation. The apparent improvement
43.8 → 40.7 in the experimental build was a comparison across versions with a different code
structure. The last row (38.6) is from a different build: when we tried the same change (computing
directly in the loop instead of `period`) in the final file, it came out at 43.8, i.e. no
difference. So we could not reproduce the speed-up to 38.6, and the final version keeps the simpler
helper function `period`.

Why, and what we learnt:
- **Most of the time was in parsing, not in finding the period.** The naive `min_period_naive`
  alone costs ~49 µs (in the final build), the whole naive solution ~110 µs. The rest (~60 µs) was
  `lines()`, `trim`, filtering empty lines and the character check `b"roygbv?".contains(&c)` (a
  pass over seven bytes for every character). Step 2 (just better splitting and a table check)
  saved ~35 µs.
- **Bit planes:** parse 23 µs + period 14.4 µs ≈ 37 µs vs. 49 µs naively (in isolation, final
  build). The speed-up of the period is large (3.4×), but the codes are short (2–8 characters), so
  building the planes costs more than the computation itself.
- **A benchmark trap:** the first version of the `planes_parse` benchmark showed 12 µs. But the
  result of `parse` was never used (only `count()` of the `Some` values), so the compiler could
  drop the writes to the planes and measure only the character check. After wrapping the result in
  `black_box` it is 23 µs. Lesson: whatever the benchmark does not use, the compiler may discard.
- **One pass over the bytes (step 5)** removed both the line splitting and reading the bytes twice:
  −17 µs. In steps 3–4 (with `split`), line splitting and the per-line overhead took roughly
  30–40 µs; we do not have an exact breakdown. Hypothesis: mispredicted branches at the end of each
  line (the lengths 2–8 are random), not verified.
- **One table for all bytes (step 6):** instead of a `match` with three branches, the most common
  case (a colour or `?`, 5 out of 6 bytes) is one comparison. −6.5 µs.
- **Early exit for ≤ 1 known colour:** half of the lines (52 %) have period 1, so they skip the
  whole shift computation. In isolation: `find` alone 28.4 µs, with the early exit 23.2, with the
  table 21.4, with both 14.5 (experimental build).
- **The tables are `const`** (`CODE`, `MULTIPLES`, `MIN_PERIOD`): the compiler computes them, they
  cost nothing at run time. A `const` block needs `while` loops (as in
  [`docs/day02.md`](day02.md)).

#### Rejected attempts

| Attempt | Time | Why rejected |
|---|---|---|
| fixed 7 shifts for length ≤ 8 (without the “≤ 1 colour” branch) | 46.0 vs. 43.9 (same build) | ~4 % slower, see the A/B test above |
| no `step_by`: an array of slots indexed by `j`, reset when `j == p` (`min_period_slots`) | 66.2 in isolation vs. 69.2; with line splitting 93.4 vs. 75.6 | 4 % faster in isolation (at the noise limit), 23 % slower in the whole solution. So `step_by` was not the problem. Hypothesis: resetting the slots and more branches per character |
| `MIN_PERIOD` table without the early exit (with line splitting) | 78.6 vs. 69.3 without the table | did not help in the whole solution, did in isolation (21.4 vs. 28.4). Unexplained |
| table without the early exit in the byte pass | 46.8 vs. 43.8 | worse than early exit + table |
| SWAR on the raw bytes (a code of ≤ 8 characters as one `u64`, shift by `8k` bits, non-zero byte test `(v + 0x7f…) & 0x80…`) | 62.1 (with line splitting) | faster than the planes in the same setting (66.9), but slower than the byte pass; works only up to 8 characters and would need its own fallback |
| `match` on `\n` / `\r` / other in the byte pass | 50.3 | replaced by a single table (step 6) |

The idea of “pruning the candidates `p`” was already in the naive version: `find` stops at the
first valid `p` and the upper bound is the length of the code. It brought no new gain.

### Tests

`cargo test --bin 04` (9 tests for part 1; the tests for part 2 are described below):
- `test_part_one`: the example from the puzzle → 16, both the naive and the optimised version;
- `test_min_period_examples`: the examples from the puzzle + `r?g` → 3 (the “only shift `p`”
  trap), `rr`, `rg`; both the naive function and `Planes::min_period`;
- `test_planes_match_naive_on_generated_barcodes`: a deterministic pseudo-random generator (the
  shared `advent_of_code::rng::XorShift`, without the `rand` library), lengths 1–64, 1/2/3/6
  colours, 0–95 % `?`. The bit planes must agree with the naive version. Covers both the table
  (≤ 8) and the general path (9–64);
- `test_part_one_matches_naive_on_generated_input`: the whole `part_one` vs. `part_one_naive` on
  a generated input with lengths 1–100 and explicitly 63, 64, 65 (the `u64` boundary);
- `test_long_barcodes_use_fallback`: codes longer than 64 positions (fallback to the naive version,
  also with `\r\n`);
- `test_input_shape`: empty input → 0, empty lines, `\r\n`, missing final `\n`;
- `test_part_one_rejects_unknown_colours`: an unknown character (including an upper-case letter)
  → `None`;
- `test_whitespace_matches_naive`: both versions reject spaces and tabs (`None`) and ignore `\r`
  anywhere in a line (`\r\n` works). There used to be a **known difference** here (the naive
  version trimmed spaces via `trim` and ignored `\r` only at the end of a line); after the code
  review the naive version is as strict as the optimised one (it splits on `\n` and drops all
  `\r`), so the comparison tests guard this too. It has no effect on the real input;
- `test_tables`: checks `MULTIPLES`, `MIN_PERIOD` and `CODE`.

### Benchmark and profiling

- `cargo bench --bench day04`: measures `min_period_naive`, `planes_parse` and `planes_min_period`
  (the helper functions in isolation on all codes; `planes_min_period` only on codes of up to 64
  positions, `Planes::parse` rejects longer ones and the benchmark skips them via `filter_map`,
  where before it would have panicked on `unwrap`) and the whole `part_one_naive` and `part_one`.
  Before measuring it checks that both versions give the same result. The result of `parse` goes
  through `black_box`, otherwise the compiler could skip building the planes (see above).
- `cargo time 4`: 44.0 µs.
- `cargo solve 4 --dhat`: **0 B in 0 allocations**. The planes (`Planes`, 40 B) are on the stack,
  the tables are `const` in the binary and the input is only read. Only the fallback for codes
  longer than 64 positions could allocate, and there are none in our input. Report:
  `dhat-heap-04-part1.json`. The naive version does not run under DHAT (`cargo solve` calls only
  `part_one`). Judging by the code it does not allocate (the lines are slices of the input; only a
  line with `\r` is copied without the `\r`), but this is not measured.

### Open questions

- Why does the same function repeatedly have a different time in different builds
  (`min_period_naive` 49 vs. 69 µs, the final algorithm 38.6 vs. 43.8 µs)? We could compare the
  generated machine code (`cargo asm` / `--emit asm`) or try `codegen-units = 1`.
- Why did the `MIN_PERIOD` table alone (without the early exit) help in isolation, but not in the
  whole solution with line splitting? The difference may be noise; re-measure on an idle machine.
- How much do mispredicted branches at the ends of lines cost? We could check with performance
  counters (on macOS e.g. Instruments), or try finding `\n` without branches (SIMD/`memchr`) and
  computing the periods in a second step.

### Result

On our input: the accepted number of instructions, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Sequential re-measurement

The tables above were produced under load (five agents were measuring concurrently). On 2026-12-08
we ran all benchmarks (`cargo bench --bench dayNN`, days 1–8) again sequentially, one after another
(load average ≈ 2.5–4.5). Criterion median:

| Measurement | Time |
|---|---|
| `part_one_naive` | 110.2 µs |
| `part_one` | **43.95 µs** |
| `min_period_naive` (all codes) | 48.7 µs |
| `Planes::parse` | 23.0 µs |
| `Planes::min_period` | 14.4 µs |

The conclusions from the tables above hold; the absolute numbers differ only by a few per cent.

### After simplification (2026-12-08)

All eight benchmarks again, sequentially, one after another, with nothing else running (load
average ≈ 2.8–3.6), this time **after simplifying the code** (see “Simplification” at the end).
Both parts, criterion median; the table above stays as history.

| Measurement | Time |
|---|---|
| `part_one_naive` / `part_one` | 99.77 µs / **43.94 µs** |
| `part_two_naive` / `part_two` | 87.38 µs / **24.65 µs** |
| `flatten` / `search_filter4` | 15.39 / 9.94 µs |

## Part 2

**Task:** the document from part 1 is not a list of codes but **one long code**: it is enough to
join the lines (drop the line endings). Again we look for the shortest list of instructions, i.e.
the smallest period `p` for which every residue class `i mod p` has at most one known colour. The
formulation from part 1 holds unchanged, only the code is no longer short. The example from the
puzzle (14 lines, 70 characters after joining) → `16` (`data/examples/04-2.txt`).

Our input after joining: **20,000 positions**, of which 6,573 are known colours (33 %), the rest
`?`. The colours are represented roughly evenly (1,010–1,152 occurrences each). The answer `p` is
in the low thousands, so a naive search has `p − 1` invalid candidates and one valid one.

### Where the work is (measured with a Python script, before optimising)

- **Invalid `p` fail immediately.** When we go class by class (positions `r, r+p, r+2p, …`) and
  stop at the first conflict, 96 % of the invalid `p` already fail in class 0, 3.5 % in
  class 1 and 0.3 % in class 2. All of them together inspect only **34,750 positions** (on average ~19
  per `p`).
- **A valid `p` must go through everything:** verifying the answer means reading all 20,000 positions.
- The order matters: if instead of class by class we went position by position from left to right
  (`i = 0, 1, 2, …`, class `i mod p`), we would find the conflict only after ~950 positions on
  average, **1,779,016** inspected positions in total, i.e. 51× more.

This suggests the design: rule out invalid `p` cheaply by class, and verify the valid `p` as fast
as possible.

### Algorithm (final)

1. **Joining** (`flatten`): one pass over the bytes via the `CODE` table from part 1. Colours and
   `?` are stored as codes 0–6 in a single `Vec<u8>`, `\n` and `\r` are skipped, anything else →
   `None`.
2. **Candidates `p = 1, 2, …`**, the first that passes both checks is the answer (`p = length`
   always passes):
   - **Cheap filter** (`classes_fit`): only the first `PREFIX_CLASSES = 4` classes, each with step
     `p` (`step_by`), stopping at the first conflict. On our input it rules out all `p − 1` invalid
     `p`.
   - **Full check** (`period_fits`): we split the code into chunks of length `p` (`chunks(p)`).
     Position `j` in each chunk belongs to class `j`, so an array `slots` of length `p` is enough
     (the colour of class `j` so far, 0 = none), and the chunks are “laid onto” it one by one: a
     conflict when both values are non-zero and different, otherwise the `slot` takes the colour.
     The inner loop is **branch-free** (`&` instead of `&&`, `if` as a value select), so the
     compiler can turn it into SIMD instructions. It branches only once per chunk (early exit).
     There is a single, reused `slots` array.

Why two checks: the full check is fast only for large `p` (long chunks). For small `p` the chunks
are short (one byte for `p = 1`), and moreover the left-to-right order finds the conflict late (see
above). The class-by-class filter, on the other hand, is fast for invalid `p` but slow for verifying
a valid one.

**Complexity:** joining O(n). The search is O(n · answer) in the worst case, i.e. O(n²) (e.g. when
the conflicts lie far to the right). On our input it is ~19 positions per invalid `p` + one full
O(n) check. Memory O(n): the joined code + the `slots` array of `p` bytes.

### Optimisations and why

> **Measured under load:** seven other agents were running concurrently (load average 3–20 during
> the measurement). It only makes sense to compare numbers from the *same* criterion run. The final
> table is from two runs in a row (load ≈ 3–6), which agreed to within ~5 %. The lead agent will
> re-measure everything sequentially on a quieter machine.

**Whole solution** (median in µs, real input):

| Step | `part_two` | What changed |
|---|---|---|
| 1. naive (`part_two_naive`) | 92.4 / 94.3 | `filter` + `collect` + check via `b"roygbv?".contains`, then `min_period_naive` from part 1 |
| 2. `flatten` + check all classes with step `p` | 36.7 (experimental build; in the final build `flatten` 15.7 + search 20.8 ≈ 36.5) | joining via the `CODE` table; search algorithm unchanged |
| 3. **final:** filter of 4 classes + full check by chunks | **25.0 / 24.6** | the valid `p` is verified with vector instructions |

**Parts separately** (final build, two runs in a row, median in µs):

| Measurement | Run 1 | Run 2 |
|---|---|---|
| `flatten` (joining + codes) | 15.7 | 15.5 |
| `min_period_naive` on the joined code (search in the naive version) | 37.2 | 37.8 |
| verifying only the answer `p`: by class (`classes_fit` over all classes) | 11.0 | 11.5 |
| verifying only the answer `p`: by chunk (`period_fits`) | **0.81** | **0.81** |
| whole search: by class only (step 2) | 20.8 | 20.2 |
| whole search: by chunk only (no filter) | 99.2 | 99.6 |
| whole search: filter of 1 class + chunks | 15.6 | 15.6 |
| whole search: **filter of 4 classes + chunks (final)** | **9.9** | **10.0** |
| whole search: filter of 16 classes + chunks | 10.0 | 10.1 |

`cargo time 4` (35,000 repetitions): **27.8 µs**. In total ≈ **3.7× faster** than the naive
version.

Why, and what we learnt:
- **The naive version spends most of its time on preparation, not on the search.** The search
  itself costs ~37 µs, the whole ~93 µs. The rest (~55 µs) is `filter` + `collect` and the
  character check via `contains` (a pass over seven bytes for every byte), just as in part 1. The
  `CODE` table does the same in ~16 µs.
- **Verifying the valid `p` by chunk is 14× faster than by class** (0.81 vs. 11 µs, the same work:
  20,000 positions). By class it is `p` short loops of ~11 elements, with a branch on every
  element and a jump of `p` bytes. By chunk it is 11 passes over an array of `p` bytes,
  contiguous and branch-free. Hypothesis: the compiler vectorised the loop (16 bytes at a time).
  0.81 µs for 20,000 positions is ~0.04 ns per position, which would hardly be possible without
  SIMD. But we did **not check** the generated machine code.
- **Without the filter the chunks are slow** (99 µs, 5× slower than searching by class only and
  10× slower than the final search): for small `p` the chunks are short and the left-to-right order
  finds the conflict late (1.78 million positions instead of 34,750).
- **Filter size:** 1 class lets through 70 invalid `p`, and the expensive check by chunk then costs
  ~6 µs extra for them. 4 classes rule out all invalid `p` on our input (according to Python, 3
  are enough); 16 classes bring nothing more. We chose 4: a small margin for other inputs, with no
  measurable cost.
- **Joining now dominates** (`flatten`, ~16 µs of ~25 µs). The search costs ~10 µs, of which
  ~9 µs is the filter for the `p − 1` invalid candidates (~5 ns per candidate).

#### Rejected attempts

| Attempt | Time | Why rejected |
|---|---|---|
| bit planes from part 1 over multiple `u64` words (`WidePlanes`: shift `k` = a shift across word boundaries, `p` holds when no multiple is a bad shift) | whole solution 91.3 vs. 36.7 (step 2, same run); building the planes 57.4, search 20.6 | building the planes for 20,000 positions is expensive (writing to four arrays for every position) and the search was not faster than by class |
| branch-free `flatten` (always write, advance the index only for a colour) | 16.2 vs. 16.0 and 16.5 vs. 16.6 (two runs) | no measurable difference → the simpler version with `push` stayed |
| only the full check by chunk, no filter | 99.2 vs. 9.9 | see above |
| filter of 1 class / 16 classes | 15.6 / 10.0 vs. 9.9 | 1 class is too few, 16 brings nothing |

The experimental functions (`WidePlanes`, `flatten_branchless`, `part_two_hybrid`) did not stay in
the repository. The filter variants can still be measured directly in the benchmark
(`search_filter0/1/4/16`, `search_strided_only`).

A side observation: `min_period_naive` from part 1 (code unchanged) came out at 69.5 µs in this
build instead of 48.7 µs, while `part_one` was 44.5 µs as before. This is another case of the
“different builds are not comparable” effect described in part 1; we do not know the cause.

### Verifying the result

- `part_two_naive` and `part_two` both give the accepted answer on the real input (the benchmark checks this via
  `assert_eq!` before measuring).
- An independent Python script (outside the repository) in two other ways: (1) it builds the list
  of `p` instructions from the known colours of the individual classes, unrolls it to 20,000
  positions and checks every known colour; (2) a completely different algorithm: all bad shifts via
  bit masks of the colours (Python big integers) and then a sieve over the multiples. Both give
  the accepted answer, and 16 on the example.

### Tests

`cargo test --bin 04` (13 tests, 4 of them for part 2):
- `test_part_two`: the example from the puzzle (`data/examples/04-2.txt`) → 16, both the naive and
  the optimised version;
- `test_part_two_edge_cases`: an empty document and empty lines → 0 (same as in part 1; the naive
  `min_period_naive` would return 1 for an empty code, so this is handled separately), all `?`, a
  single colour, a period across line endings, `\r\n`, an unknown character and a space → `None`,
  `r` + 98× `?` + `g` → 2 (the only bad shift is 99, so all its divisors fail; the “only shift `p`”
  trap from part 1 on a large scale), repeated `rgbyov?` → 7;
- `test_period_checks_match_reference_for_every_p`: `period_fits` and `classes_fit` for **every**
  `p` (not just the answer) vs. a simple reference function. This matters because in `part_two`
  the filter would mask a bug in the full check for invalid `p`. Lengths 1–100 including 64/65;
- `test_part_two_matches_naive_on_generated_input`: random codes (answer ≈ length) as well as
  **periodic** documents (a random base of length 1/3/10/37 repeated over and over, some positions
  overwritten with `?`, cut into lines of 1–8 characters), so small answers are tested too (the
  test checks that the answer is at most the period of the base). Lengths up to 1,000.

### Benchmark and profiling

- `cargo bench --bench day04`: the group `day04_part2` measures `flatten`, the naive search,
  verifying only the answer both ways, the whole search with different filter sizes, and the whole
  `part_two_naive` and `part_two`. Before measuring it checks that both versions agree.
- `cargo time 4`: 27.8 µs (part 1: 43.3 µs).
- `cargo solve 4 --dhat`: **25,910 B in 2 allocations**, 0 B at the end. Report:
  `dhat-heap-04-part2.json`.
  - 24,038 B (in the report an allocation via `Vec::with_capacity`): `flatten` reserves
    `input.len()` bytes (the whole input). The line endings (4,038 B) are not written into it, so
    ~16 % stays unused; one allocation instead of growing step by step.
  - `p` B (in the report an allocation via `reserve`, i.e. `extend_from_slice`): the `slots`
    array for the full check, exactly `p` = the answer. That this is the only other allocation
    confirms that no smaller `p` passed the filter. Otherwise `slots` would have been allocated
    earlier with a smaller capacity and then grown (more blocks).
  - The naive version does not run under DHAT (`cargo solve` calls only `part_two`). Judging by the
    code it allocates one `Vec` with the joined code (growing step by step), but this is not
    measured.

### Open questions

- Is the loop in `period_fits` really vectorised? Check in `--emit asm` / `cargo asm` (the machine
  is `arm64`, so look for NEON vector instructions, e.g. `cmeq`, `bsl`).
- Joining (`flatten`) is now most of the time. We could avoid creating codes and work directly
  with ASCII (`?` instead of 0) and do the character check separately with a table-free comparison
  (which vectorises), or copy whole lines (`extend_from_slice`). But the lines are short (2–8
  characters), so the gain is uncertain. Not tried.
- The worst case is O(n²). Is there an input where the filter does not help (conflicts only far to
  the right in higher classes)? It could be avoided by computing all bad shifts via FFT
  (correlation of the colours, O(n log n)) and a sieve over the multiples. Unnecessary for our
  input.
- The choice `PREFIX_CLASSES = 4` is tuned to our input.

### Result

On our input: the accepted number of instructions, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-08).

## Simplification (2026-12-08)

Code clean-up without changing the answers (`tests/answers.rs`: 16/16). Criterion against a saved
baseline from the same day (median, µs, nothing else running).

- Tests only: the code generator `barcode` uses the shared `XorShift` instead of its own LCG;
  `periodic_document` draws the line length (1–8) directly, the “advancing” call
  `barcode(seed, 1, 1, 0)` is gone. The tests cover the same lengths, colours and shares of `?`.
  Solution code unchanged.
