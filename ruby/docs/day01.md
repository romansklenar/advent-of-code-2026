# Day 1: Dusty Shed (Ruby)

Solution: [`lib/advent_of_code/day01.rb`](../lib/advent_of_code/day01.rb) · tests:
[`test/day01_test.rb`](../test/day01_test.rb) · benchmark: [`bench/day01.rb`](../bench/day01.rb) · other
languages: [Rust](../../rust/docs/day01.md), [Go](../../go/docs/day01.md),
[Swift](../../swift/docs/day01.md), [Kotlin](../../kotlin/docs/day01.md),
[Python](../../python/docs/day01.md), [Elixir](../../elixir/docs/day01.md),
[Elm](../../elm/docs/day01.md), [Rattle](../../rattle/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs, one per line. Part 1: the product of the three most frequent IDs.
Part 2: the product of the three least frequent IDs (of those present in the list).

Contract: on equal counts the smaller ID wins (the puzzle does not say). Fewer than three distinct
IDs means no answer (`nil`). Whitespace and blank lines are skipped; anything that is not a decimal
integer raises `ArgumentError` (`Integer(id, 10)`, not `to_i`, so a stray word is not ID 0).

## Algorithm

Count with `tally`, then keep three candidates with `max_by(3)` / `min_by(3)` instead of sorting
every ID. The key `[count, ∓id]` breaks ties towards the smaller ID; the common community form
`max_by(3) { count }` leaves ties to the hash order, which `test_ties_go_to_the_smaller_id` catches.
This is also the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)).

Complexity: O(n) to count n lines, O(k) to select among k distinct IDs. Memory O(n + k).

## Best variant

None: the reference is the best. A faster twin (count array, packed integer key) was removed for
readability on 2026-12-12, see below.

## Naive version

`part_one_naive` / `part_two_naive` count line by line into `Hash.new(0)`, sort all pairs with
`sort_by` and take the first three.

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | 1.37 ms | 483.4 µs | – |
| 2 | 1.37 ms | 489.1 µs | – |

The reference is 2.8× faster than the naive version in both parts, as on the Mac (2.85×).

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, YJIT on, benchmark-ips, real input, 2026-12-09, other agents running (preliminary).

| Version | Time | |
|---|---|---|
| naive: `each_line` + `Hash.new(0)` + `sort_by` + `first(3)` | 582 µs | |
| `split` + `tally` + `min_by(3)` | 205 µs | 2.85× faster |
| the same with strict `Integer(id, 10)` instead of `to_i` | +6 % | |
| 2026-12-12: `max_by(3)` / `min_by(3)`, no fast twin | 220 µs (old version 239 µs in the same run) | |

Steps measured separately (2026-12-09, still with `to_i`):

| Step | Variant | Time |
|---|---|---|
| counting | `split.map!(&:to_i).tally` | 138 µs |
| | `lines.map(&:to_i).tally` | 147 µs |
| | `each_line` + `Hash.new(0)` | 144 µs |
| | `scan(/\d+/)` + `tally` | 273 µs |
| | count array `counts[id] += 1` in a loop | 93 µs |
| | `tally` over strings (no conversion to numbers) | 106 µs |
| selection | `sort_by { [-n, id] }.first(3)` (naive) | 387 µs |
| | `min_by(3) { [-n, id] }` | 69 µs |
| | `min_by(3)` with a single integer key `-n * 10⁶ + id` | 22 µs |

Selection without sorting is the big gain; a regex is the slowest parser (a `MatchData` per number).

## Rejected

- **Count array and a packed integer key** (`part_one_fast` / `part_two_fast`, 2026-12-09 to
  2026-12-12): under YJIT a `while` loop over an array beats `tally` over a hash, and one integer
  key `count * span + (id - min)` lets `Array#min(3)` run in C. 1.31× / 1.38× faster than the
  reference in the last head-to-head run (load ≈ 9.5), but some 45 lines of loops, a packed key and
  a sparse fallback, and the key outgrew 64 bits for IDs far apart. Removed under the rule that
  readability mostly outweighs speed (user decision, 2026-12-12).
- **`tally` over strings:** only ~10 % faster as a whole (181 vs. 207 µs), and IDs compared as
  text order wrongly (`"10" < "9"`).

## Tests

`test/day01_test.rb`, every version of each part: the example, ties (including a tie for third
place in both parts), fewer than three IDs and empty input (`nil`), blank lines and `\r\n`, a word
instead of a number (`ArgumentError`), huge and negative IDs, and 200 random inputs
(`Random.new(2026)`) where the reference must match the naive version.

## Spinel

Compiles without changes and gives CRuby's answers (2026-12-09, again after the 2026-12-12
readability pass; again on the current code in the 2026-12-19 run of
[`../../docs/benchmarks.md`](../../docs/benchmarks.md), which checks the answers). The only large
number is the product itself, which Spinel raises on if it exceeds Int64.
