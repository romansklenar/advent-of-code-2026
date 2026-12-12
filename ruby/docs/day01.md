# Day 1: Dusty Shed (Ruby)

Solution: [`lib/advent_of_code/day01.rb`](../lib/advent_of_code/day01.rb) ·
tests: [`test/day01_test.rb`](../test/day01_test.rb) · benchmark: [`bench/day01.rb`](../bench/day01.rb) ·
Rust version: [`rust/docs/day01.md`](../../rust/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs, one per line. Part 1: the product of the three most frequent IDs.
Part 2: the product of the three least frequent IDs (of those present in the list). On equal counts
we take the smaller ID. Fewer than three distinct IDs means there is no answer (`nil`).

## The Ruby solution

Both parts are one method chain; they differ only in the sort key:

```ruby
input.split.map! { |id| Integer(id, 10) }.tally.min_by(3) { |id, count| [-count, id] }  # part 1
input.split.map! { |id| Integer(id, 10) }.tally.min_by(3) { |id, count| [count, id] }   # part 2
```

- `String#split` without an argument splits on any whitespace, so it handles blank lines and `\r\n`
  by itself.
- `Array#tally` returns a hash `{ id => count }`.
- `Enumerable#min_by(n)` keeps only the `n` best candidates; it does not have to sort everything.
  The key `[-count, id]` is an array: Ruby compares arrays element by element, so the second element
  breaks ties (the smaller ID wins).

**Complexity:** O(n) for counting (n lines), O(k) for the selection (k distinct IDs). Memory O(n + k).

The naive version (`part_one_naive`, `part_two_naive`) reads line by line into `Hash.new(0)`, sorts
all pairs (`sort_by`) and takes the first three.

## Optimisations and measurements

Ruby 4.0.10, YJIT on, benchmark-ips, real input (2,018 lines, 500 distinct IDs).

| Version | Time | |
|---|---|---|
| naive: `each_line` + `Hash.new(0)` + `sort_by` + `first(3)` | 582 µs | |
| **final:** `split` + `tally` + `min_by(3)` | **205 µs** | 2.85× faster |
| final with strict `Integer(id, 10)` instead of `to_i` (after code review) | +6 % | a word in the input raises `ArgumentError` instead of counting as ID 0 |

Breakdown by step (microbenchmark, same input):

| Step | Variant | Time |
|---|---|---|
| counting | `split.map!(&:to_i).tally` (final) | 138 µs |
| | `lines.map(&:to_i).tally` | 147 µs |
| | `each_line` + `Hash.new(0)` | 144 µs |
| | `scan(/\d+/)` + `tally` | 273 µs |
| | count array `counts[id] += 1` in a loop | 93 µs |
| | `tally` over strings (no conversion to numbers) | 106 µs |
| selection | `sort_by { [-n, id] }.first(3)` (naive) | 387 µs |
| | `min_by(3) { [-n, id] }` (final) | 69 µs |
| | `min_by(3)` with a single integer key `-n * 10⁶ + id` | 22 µs |

Why:
- **The biggest gain is selection without sorting.** `sort_by` builds a key array for each of the
  500 pairs and sorts them all. `min_by(3)` goes through them once and keeps three candidates.
- **A regex is the slowest parser.** `scan` runs a regular expression and allocates a `MatchData`
  for each number. `split` without an argument is specially optimised in C.
- **Count array and a single integer key: now `part_one_fast` / `part_two_fast`.** Originally
  rejected for readability. The user's decision of 2026-12-09: keep both, the readable optimised
  version and the fastest measured one, so both variants now live in the fast twins:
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
- **Rejected: tally over strings.** The whole pipeline is only ~10 % faster with it (measured as a
  whole, 181 vs. 207 µs), and comparing IDs as text would be wrong (`"10" < "9"`). The key would have
  to be converted anyway.

Lesson for Ruby: what runs in C (`split`, `tally`, `min_by`) and allocates little is fast. YJIT,
however, narrows the gap, and a simple loop over an array can overtake a C method over a hash.

## Tests

`bundle exec rake test TEST=test/day01_test.rb`. Each test runs for the naive, the optimised and the
fast version:

- the example from the puzzle: 186,276 and 193,050;
- ties at the third place are won by the smaller ID;
- fewer than three distinct IDs and an empty input return `nil`;
- blank lines and `\r\n`;
- a word instead of a number raises `ArgumentError` (all versions);
- huge (10¹⁸) and negative IDs: the fast version counts via `tally` instead of a huge array;
- 200 random inputs (`Random.new(2026)`, deterministic, about a third of them with a few IDs up to
  10⁹, so that both branches of the fast version run): the optimised and the fast version must match
  the naive one.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

`bundle exec rake 'profile[1]'` (stackprof, wall clock, part 1; part 2 looks the same):
`String#split` 19 %, `Array#map!` + `String#to_i` 27 %, key comparison `Array#<=>` in `min_by` 17 %,
`tally` 11 %, GC 9 %. memory_profiler: one run allocates 153 kB in 3,022 objects (2,018 strings from
`split`, ~500 key arrays, the number array and the hash) and nothing is retained (retained 0 B).

## ActiveSupport

The solution does not use ActiveSupport. It should therefore go into Spinel unchanged.

Watch out with the fast version: the key `count * span + offset` is small for our input (span 899),
but for IDs far apart (e.g. 10¹⁸) it outgrows 64 bits and CRuby turns it into a bignum. CRuby
computes it correctly (test `test_huge_and_negative_ids`); Spinel has no bignums, so there the fast
version would be valid only for `count * span` below 2⁶².

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`benchmarks.md`](benchmarks.md), including a comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel unchanged, and the binary gives the same answers as CRuby
(on the real input and the examples). The concerns in the section above thus did not materialise for
this code. Measurements of CRuby + YJIT vs. Spinel: [`spinel.md`](spinel.md).
