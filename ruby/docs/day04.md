# Day 4: Perilous Pier (Ruby)

Solution: [`lib/advent_of_code/day04.rb`](../lib/advent_of_code/day04.rb) · tests:
[`test/day04_test.rb`](../test/day04_test.rb) · benchmark: [`bench/day04.rb`](../bench/day04.rb) · other
languages: [Rust](../../rust/docs/day04.md), [Go](../../go/docs/day04.md),
[Swift](../../swift/docs/day04.md), [Kotlin](../../kotlin/docs/day04.md),
[Python](../../python/docs/day04.md), [Elixir](../../elixir/docs/day04.md),
[Elm](../../elm/docs/day04.md), [Rattle](../../rattle/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line is a barcode made of the colours `r o y g b v`; unreadable positions are `?`. The printer
gets a list of colours and repeats it until the code has the required length; a `?` may get any
colour. So the shortest list is the smallest **period** `p` of the code: one where every residue
class (positions `i, i + p, i + 2p, …`) holds at most one known colour. `p` = the length of the
code always works.

- Part 1: the sum of the periods of all lines (many lines repeat).
- Part 2: the whole document is one code, line breaks dropped.

Trap: comparing the code with its shift by `p` is not enough, since all positions a **multiple** of
`p` apart form one class. For `r?g` shift 1 is fine but shift 2 is not, so the answer is 3, not 1.

Contract: anything but `roygbv?` and whitespace raises `ArgumentError`; blank lines and `\r\n` are
skipped. An empty document gives 0 in part one (an empty sum) and nil in part two (no code to
print; so does Rust's reference, while its best variant returns 0).

## Algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)): try periods from 1
upwards and check each class by class, stopping at the first class with two known colours. A wrong
period almost always fails within the first class (after about 19 positions on average, as the first Rust version
measured); walking left to right would find the conflict only after hundreds of positions. Part one
solves every line, repeated ones too, as the other ports do (decision 2026-12-19).

Complexity: worst case O(n · answer), i.e. O(n²) per code; memory O(n) for the joined code.

## Best variant

`part_one_best` / `part_two_best`: part one solves each distinct barcode once (`tally`, then the
period times its count), and the loops over periods and offsets are `while` loops instead of
`find` and `period.times` (no block called from C, no non-local `return`). They share `checked`
and `one_color?` with the reference. Measured 2026-12-19, our own warm loop (median per call)
under CRuby + YJIT, best and reference alternating in one process on the real input, load average
3.8–4.9, so provisional: part 1 1.55 → 0.55 ms (2.8×, mostly the dedup), part 2 0.29 → 0.17 ms
(1.7×).

## Naive version

The same period search, but each period checked left to right (`each_char.with_index.all?` with
an array holding the colour of each class).

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | 15.25 ms | 3.12 ms | 1.07 ms |
| 2 | 243.14 ms | 695.0 µs | 430.6 µs |

Against the naive version the reference is 4.9× and 350× faster, the best variant 14× and 565×.

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, YJIT, benchmark-ips, real input, 2026-12-09, load average 5–6, so preliminary; part 1
then still had the `tally` dedup. Without it (the shared reference) part 1 went 1.2 → 1.7 ms, part
2 0.31 → 0.32 ms (our own warm loop, load average 3.4–4.2).

| Version | Part 1 | Part 2 |
|---|---|---|
| naive | 6.16 ms | 107.7 ms |
| 2026-12-09 | 1.20 ms (5.1×) | 0.30 ms (357×) |

Steps (scripts outside the repository; part 1 with `tally` from the third row; part 2 on the code
joined in advance):

| Step | Part 1 | Part 2 |
|---|---|---|
| naive: left to right, `each_char.with_index.all?` | 6.8 ms | 129 ms |
| by classes: `p.times.all?` + `step(...).all?` (enumerators) | – | 3.80 ms |
| by classes: `(0...p).all?` + `offset.step(n - 1, p) { }` | 3.09 ms | 1.37 ms |
| … + `one_color?` as a `while` loop over `getbyte` | 2.27 ms | 0.61 ms |
| … + `period.times { return false unless … }` instead of `(0...p).all?` | 1.21 ms | 0.28 ms |

The order of the check is the algorithm; the rest is YJIT: `Integer#step`, `Range#each` and
`Enumerable#all?` call the block from C, which YJIT cannot compile together with it, while
`Integer#times` is written in Ruby (since 3.3). `String#delete` instead of `split.join` for part 2:
16 vs. 190 µs (one string instead of one per line). `tally` in part 1 gave 2.77 → 2.11 ms when
added.

Rejected:

| Attempt | Time | Why rejected |
|---|---|---|
| `one_color?` via `offset.step(n - 1, period) { }` | part 2: 1.37 vs. 0.61 ms | 2.2× slower (block called from C) |
| `one_color?` via `ceildiv(period).times` | part 2: 0.85 vs. 0.61 ms | reads worse than `while` and is slower |
| `(offset...n).step(period) { }` | part 2: 1.53 ms | the slowest block variant |
| `1.upto(n) { … return p }` instead of `find` | part 1: 1.01 vs. 1.21 ms | `find` says what we do |
| shortcut "at most one colour → 1" | part 1: 2.21 vs. 2.11 ms (with `tally`) | few distinct codes have a single colour |
| not trying `p` = length | part 1: 2.09 vs. 2.11 ms | within noise |
| checking the valid period by columns (`each_slice` + `transpose`) | part 2: 2.68 ms | allocates per row and column |
| starting at the number of distinct colours (an external idea) | not measured | needs a guard for `"???"` and skips at most periods 1–5 |

Considered, not tried: bad shifts as bit masks in one Integer and a sieve over multiples; the
masks would be bignums (not in Spinel), and the class search already inspects few positions.

## Tests

`test/day04_test.rb`, every version of each part: the examples, single codes including the
multiples trap, a period across line breaks, empty documents, blank lines and `\r\n`, unknown
characters, 300 random documents (`Random.new(2026)`), and 200 periodic documents (a short base
repeated, mostly `?`, cut into short lines) where the search has to reject many periods before
it accepts a small one.

## Spinel

Compiles and gives CRuby's answers; no number comes near 64 bits. An early `tally.sum { |barcode,
count| }` hit a C code generation bug in Spinel f7e6711777, fixed in 83f314c0a8 (CI moved there on
2026-12-13). The naive part 2 was 10× slower in Spinel than in CRuby, because
`each_char.with_index.all?` built the whole array of characters first (reported, fixed in
7f5ce427d7). Checked again on the current code in the 2026-12-19 run of
[`../../docs/benchmarks.md`](../../docs/benchmarks.md), which checks the answers.
