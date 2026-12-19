# Day 1: Dusty Shed (Ruby)

Solution: [`lib/advent_of_code/day01.rb`](../lib/advent_of_code/day01.rb) ·
tests: [`test/day01_test.rb`](../test/day01_test.rb) · benchmark: [`bench/day01.rb`](../bench/day01.rb) ·
Rust version: [`rust/docs/day01.md`](../../rust/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs, one per line. Part 1: the product of the three most frequent IDs.
Part 2: the product of the three least frequent IDs (of those present in the list). On equal counts
we take the smaller ID. Fewer than three distinct IDs means there is no answer (`nil`).

## Best variant

None: the best is the reference (`part_one` / `part_two`): this port's `tally` + `max_by(3)` is the
shared reference, and the code did not change for it. (A faster twin was retired on 2026-12-12, see
below, well before; it is not restored.)

## The Ruby solution

Both parts are one method chain (since 2026-12-12 in the shape most community solutions use);
they differ only in which end of the ranking they take:

```ruby
def part_one(input) = product_of_ids(tally(input).max_by(3) { |id, count| [count, -id] })
def part_two(input) = product_of_ids(tally(input).min_by(3) { |id, count| [count, id] })

def tally(input) = input.split.map { |id| Integer(id, 10) }.tally
```

- `String#split` without an argument splits on any whitespace, so it handles blank lines and `\r\n`
  by itself.
- `Array#tally` returns a hash `{ id => count }`.
- `Enumerable#max_by(n)` / `min_by(n)` keep only the `n` best candidates; they do not have to sort
  everything. The key is an array: Ruby compares arrays element by element, so the second element
  breaks ties. Our tie rule (the puzzle does not say; see the Task section) is "the smaller ID wins"
  in both parts, so part 1 (where the
  *biggest* key wins) uses `-id`, part 2 uses `id`. The common community form `max_by(3) { count }`
  is shorter but leaves ties to the hash order; our test `test_ties_go_to_the_smaller_id` has a tie
  for third place in both parts that tells them apart.
- `Integer(id, 10)` instead of `to_i`: a stray word raises `ArgumentError` instead of becoming ID 0.
- `product_of_ids` returns `nil` for fewer than three distinct IDs.

**Complexity:** O(n) for counting (n lines), O(k) for the selection (k distinct IDs). Memory O(n + k).

The naive version (`part_one_naive`, `part_two_naive`) reads line by line into `Hash.new(0)`, sorts
all pairs (`sort_by`) and takes the first three.

## Optimisations and measurements

Ruby 4.0.10, YJIT on, benchmark-ips, real input (2,018 lines, 500 distinct IDs).

| Version | Time | |
|---|---|---|
| naive: `each_line` + `Hash.new(0)` + `sort_by` + `first(3)` | 582 µs | |
| **final (2026-12-09):** `split` + `tally` + `min_by(3)` | **205 µs** | 2.85× faster |
| final with strict `Integer(id, 10)` instead of `to_i` (after code review) | +6 % | a word in the input raises `ArgumentError` instead of counting as ID 0 |
| 2026-12-12: `max_by(3)` / `min_by(3)`, `map` instead of `map!`, no fast twin | 220 µs (old main 239 µs in the same run) | readability pass, see below |

Breakdown by step (microbenchmark, same input). History: measured on 2026-12-09 *before* the switch
to strict parsing, so the counting rows use `to_i`; `Integer(id, 10)` adds about 6 % to the whole
call (see the table above), and the code now uses it everywhere:

| Step | Variant | Time |
|---|---|---|
| counting | `split.map!(&:to_i).tally` (final at the time) | 138 µs |
| | `lines.map(&:to_i).tally` | 147 µs |
| | `each_line` + `Hash.new(0)` | 144 µs |
| | `scan(/\d+/)` + `tally` | 273 µs |
| | count array `counts[id] += 1` in a loop | 93 µs |
| | `tally` over strings (no conversion to numbers) | 106 µs |
| selection | `sort_by { [-n, id] }.first(3)` (naive) | 387 µs |
| | `min_by(3) { [-n, id] }` (final at the time) | 69 µs |
| | `min_by(3)` with a single integer key `-n * 10⁶ + id` | 22 µs |

Why:
- **The biggest gain is selection without sorting.** `sort_by` builds a key array for each of the
  500 pairs and sorts them all. `min_by(3)` goes through them once and keeps three candidates.
- **A regex is the slowest parser.** `scan` runs a regular expression and allocates a `MatchData`
  for each number. `split` without an argument is specially optimised in C.
- **Count array and a single integer key: rejected for readability (2026-12-12).** First rejected
  for readability, then kept from 2026-12-09 to 2026-12-12 as `part_one_fast` / `part_two_fast`
  (the user's decision then: keep the readable and the fastest version side by side). On
  2026-12-12 the user decided that readability mostly outweighs speed: a fast twin stays only for
  a substantial measured gain. Here it saved about 55–70 µs per call (1.3–1.5×) for some 45 lines
  of `while` loops, a packed sort key and an Array/Hash fallback, so it was removed. What it did
  (kept as history):
  - *Count array:* with YJIT a `while` loop in Ruby (93 µs) is faster than `tally` in C (138 µs),
    because array indexing is cheaper than a hash. We do not need to know the largest ID up front:
    first `ids.minmax` (in C), and the array has size `span = max - min + 1`. If it would be sparse
    (more than 4 slots per ID, e.g. huge or negative IDs far apart), counting falls back to `tally`,
    so memory never grows beyond the readable version's.
  - *Single integer key:* `sign * count * span + (id - min)` instead of the array `[-n, id]`.
    Because `id - min` lies in `0...span`, it sorts the same as the pair (count first, then the
    smaller ID on ties) and works for arbitrary IDs, not only below 10⁶ like the original
    `-n * 10⁶ + id`. The selection is then `Array#min(3)` over numbers in C, and the ID is recovered
    as `key % span + min`.
  - Parsing stays strict, `Integer(id, 10)` (a word raises `ArgumentError`).
  - Measurement (`rake 'bench[1]'`, YJIT, real input; other agents were running at the same time,
    load average ≈ 3.7): part 1 optimised 217 µs, **fast 145 µs (1.50×)**, naive 610 µs;
    part 2 216 µs, **147 µs (1.47×)**, 610 µs.
  - Last measurement before removal (2026-12-12, head-to-head in one process, load average ≈ 9.5,
    provisional): part 1 old main 239 µs, fast 168 µs, new main 220 µs; part 2 249 µs, 161 µs,
    222 µs. So the twin was 1.31× (part 1) and 1.38× (part 2) faster than the new main version.
- **Rejected: tally over strings.** The whole pipeline is only ~10 % faster with it (measured as a
  whole, 181 vs. 207 µs), and comparing IDs as text would be wrong (`"10" < "9"`). The key would have
  to be converted anyway.

### Readability pass (2026-12-12)

A comparison with community solutions showed the file was 2–3× longer than needed. Changes:

- the fast twins and their helpers (`fast_product`, `dense_keys`, `sparse_keys`,
  `DENSE_SLOTS_PER_ID`) removed, see above;
- part 1 now reads "the three biggest by count" (`max_by(3)` with `[count, -id]`) instead of "the
  three smallest by negated count" (`min_by(3)` with `[-count, id]`), so the two parts differ only
  in `max_by`/`min_by` and the sign of the tie-breaker;
- `ranking` inlined, `product_of_first_three` renamed to `product_of_ids`, `map!` → `map` (no
  measurable difference).

`lib/advent_of_code/day01.rb`: 82 → 34 lines. Timing (provisional: other agents were running,
load average 9–14): `rake 'bench[1]'` before part 1 / 2 optimised 362 / 323 µs, fast 214 / 223 µs,
naive 1.05 / 1.10 ms (load ≈ 12–22); after 213 / 211 µs, naive 648 / 718 µs (load ≈ 12–14).
The same-run comparison above (220 vs 239 µs) is the more reliable one: the new main version is
not slower than the old one.

Lesson for Ruby: what runs in C (`split`, `tally`, `min_by`) and allocates little is fast. YJIT,
however, narrows the gap, and a simple loop over an array can overtake a C method over a hash.

## Tests

`bundle exec rake test TEST=test/day01_test.rb`. Each test runs for the naive and the optimised
version:

- the example from the puzzle: 186,276 and 193,050;
- ties are won by the smaller ID, including a tie for third place in both parts (which a key on the
  count alone would get wrong);
- fewer than three distinct IDs and an empty input return `nil`;
- blank lines and `\r\n`;
- a word instead of a number raises `ArgumentError` (all versions);
- huge (10¹⁸) and negative IDs;
- 200 random inputs (`Random.new(2026)`, deterministic, about a third of them with a few IDs up to
  10⁹): the optimised version must match the naive one.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

`bundle exec rake 'profile[1]'` (stackprof, wall clock, part 1, 2026-12-12; part 2 looks the same):
`String#split` 17 %, key comparison `Array#<=>` in `max_by` 16 %, `Kernel#Integer` 14 %, `tally`
13 %, `Array#map` 9 %, `max_by` itself 7 %, GC 11 %. memory_profiler: one run allocates 170 kB in
3,023 objects (2,018 strings from `split`, ~500 key arrays, the number array and the hash) and
nothing is retained (retained 0 B).

History (2026-12-09, with `to_i` and `min_by`): `String#split` 19 %, `Array#map!` + `String#to_i`
27 %, `Array#<=>` 17 %, `tally` 11 %, GC 9 %; 153 kB in 3,022 objects.

## ActiveSupport

The solution does not use ActiveSupport. It should therefore go into Spinel unchanged.

(History: the removed fast version packed `count * span + offset` into one key, which for IDs far
apart, e.g. 10¹⁸, outgrows 64 bits; CRuby turns it into a bignum, Spinel has none. The main version
has no such limit beyond the product itself.)

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`docs/benchmarks.md`](../../docs/benchmarks.md), including a comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel unchanged, and the binary gives the same answers as CRuby
(on the real input and the examples). The concerns in the section above thus did not materialise for
this code. Measurements of CRuby + YJIT vs. Spinel: [`spinel.md`](spinel.md).

On 2026-12-12 the readability version (now with `max_by(3)`) was compiled again from a temporary
entry with the remaining four methods: the binary gives CRuby's answers on the real input, the
example and the tie-for-third-place input. (`spinel/day01.rb` still lists the removed fast methods
until `rake spinel:entries` regenerates it.)
