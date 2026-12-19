# Day 4: Perilous Pier (Ruby)

Solution: [`lib/advent_of_code/day04.rb`](../lib/advent_of_code/day04.rb) ·
tests: [`test/day04_test.rb`](../test/day04_test.rb) · benchmark: [`bench/day04.rb`](../bench/day04.rb) ·
Rust version: [`rust/docs/day04.md`](../../rust/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line is a barcode made of the colours `r o y g b v`; unreadable positions are `?`. The printer
gets a list of colours and repeats it over and over until the code has the required length; a
position with `?` may get any colour. So the shortest list is the smallest **period** `p` of the
code: one where every residue class (positions `i, i + p, i + 2p, …`) holds at most one known
colour. `p` = the length of the code always works.

- Part 1: the sum of the periods of all lines (our input: thousands of short lines, many of
  them repeated).
- Part 2: the whole document is one code, line breaks are dropped (one long code, mostly
  unreadable positions; answer: see `data/answers.txt`).

Trap: comparing the code with its shift by `p` is not enough. All positions a **multiple** of `p`
apart form the same class. For `r?g` shift 1 is fine but shift 2 is not, so the answer is 3, not 1.

## Shared reference algorithm (2026-12-19)

`part_one` / `part_two` are the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)):
the class-by-class period search below. What changed:

- **No `tally` dedup in part one:** every line is solved on its own, repeated barcodes too, as
  in the other ports, so the benchmark measures the same work.
- **Character validation:** one `count` over the whole text; anything but `roygbv?` and
  whitespace raises `ArgumentError`. Empty: part one 0 (an empty sum), part two nil.
- **`part_one_fast` / `part_two_fast` removed** (the same search with `while` loops over the
  periods and offsets): one algorithm per language in the benchmark, the readable form in Ruby.

Timing: our own warm loop under CRuby + YJIT, one process per run, before and after on the same day, load average 3.4–4.2 with other agents running, so provisional: part 1 1.2 → 1.7 ms (the dedup is gone), part 2 0.31 → 0.32 ms.

## Best variant

`part_one_best` / `part_two_best` bring back the `_fast` twins removed for the shared reference: part
one solves each distinct barcode once (`tally`, then the period times its count), and both loops over
periods and offsets are `while` loops (`min_period_best`, `fits_best?`). They share `checked` (the
character validation) and `one_color?` with the reference. Tests, benchmarks, the Spinel entries and
the answers check run them with the other versions.

Measured 2026-12-19: our own warm loop (median per call) under CRuby + YJIT, best and reference alternating in one process on the real input, load average 3.8–4.9 with other agents running, so provisional. Part 1 1.55 → 0.55 ms (2.8×, mostly the dedup), part 2 0.29 → 0.17 ms (1.7×).

## The Ruby solution

*This section still describes the search; the changes are listed in the section above.*

Both parts share one function `min_period(barcode)`:

```ruby
def min_period(barcode)
  (1..barcode.size).find { |period| fits?(barcode, period) }
end

def fits?(barcode, period)
  period.times { |offset| return false unless one_color?(barcode, offset, period) }
  true
end
```

`one_color?` walks one class (`offset, offset + period, …`) with a `while` loop over
`String#getbyte` (numbers, no one-character strings) and stops at the first second colour.

- Part 1: `checked(input).split.sum { |barcode| min_period(barcode) }`. `split` without an
  argument handles empty lines and `\r\n`; every line is solved, repeated ones too.
- Part 2: `min_period(checked(input).delete(WHITESPACE))`. An empty document returns `nil` (no
  code to print; `(1..0).find` is `nil`). The Rust version returns 0; part 1 returns 0 here too
  (an empty sum).

**Why class by class, not left to right:** an invalid period almost always hits a conflict already
in the first class (according to the Rust notes after ~19 positions on average). Walking left to
right finds the conflict only after hundreds of positions on average, about 50× more work over
all rejected candidates. The valid period has to be checked in full, but that happens only once.

**Complexity:** worst case O(n · answer), i.e. O(n²) per code. Memory O(n) (the joined code),
nothing else: part 2 allocates 2 objects.

The naive version (`part_one_naive`, `part_two_naive`) tries periods the same way, but checks each
one left to right via `each_char.with_index.all?` with a `pattern` array (the colour of each
class), and for part 2 joins the lines via `split.join`.

## Optimisations and measurements

> **Preliminary numbers (2026-12-09):** other agents were running at the same time (load average
> 5–6). Only numbers from the same run are worth comparing.

Ruby 4.0.10, YJIT enabled, benchmark-ips, real input (`rake 'bench[4]'`). Part 1 here still had
the `tally` dedup (see below).

| Version | Part 1 | Part 2 |
|---|---|---|
| naive | 6.16 ms | 107.7 ms |
| **final** | **1.20 ms** (5.1×) | **0.30 ms** (357×) |

Steps (microbenchmarks in scripts outside the repository, real input). Part 1 from the third row
on includes `tally`; part 2 is measured on the code joined in advance (without
`delete`/`split.join`):

| Step | Part 1 | Part 2 |
|---|---|---|
| naive: left to right, `each_char.with_index.all?` | 6.8 ms | 129 ms |
| by classes: `p.times.all?` + `step(...).all?` (enumerators) | – | 3.80 ms |
| by classes: `(0...p).all?` + `offset.step(n - 1, p) { }` | 3.09 ms | 1.37 ms |
| … + `one_color?` as a `while` loop | 2.27 ms | 0.61 ms |
| … + `period.times { return false unless … }` instead of `(0...p).all?` (**final**) | 1.21 ms | 0.28 ms |

Why:
- **The biggest gain is the order of the check (by classes).** That is the algorithm, not a Ruby
  trick.
- **Blocks called from C are expensive.** `Integer#step`, `Range#step`, `Range#each` and
  `Enumerable#all?` are written in C and call the block through the C → Ruby interface, which YJIT
  cannot compile together with the block. `Integer#times` has been written in Ruby since Ruby 3.3,
  so YJIT compiles it together with the block. That is why `period.times { return false unless … }`
  beats `(0...period).all?` by 2× and `while` beats `step` with a block by 2.2×. Enumerators
  (`p.times.all?`, `step(...).all?`) are another 2.8× worse: an enumerator object and one more
  layer of calls.
- **`String#delete` instead of `split.join`:** 16 µs vs. 190 µs. `split` creates one string per line,
  `delete` one. For part 2 this was 0.83 → 0.65 ms (measured in the module).
- `getbyte` instead of `barcode[i]`: `String#[]` allocates a new string for every character,
  `getbyte` returns an Integer.

**The `tally` dedup (removed 2026-12-19).** Until then part 1 was
`split.tally.sum { |barcode, count| min_period(barcode) * count }`, solving each distinct code
once: 2.77 → 2.11 ms when it was added. The shared reference solves every line, so the benchmark
measures the same work in every language; part 1 went from 1.2 to 1.7 ms.

### Rejected attempts

| Attempt | Time | Why rejected |
|---|---|---|
| `one_color?` via `offset.step(n - 1, period) { }` | part 2: 1.37 vs. 0.61 ms | reads best, but 2.2× slower (block called from C) |
| `one_color?` via `(n - offset).ceildiv(period).times { |k| … offset + k * period }` | part 2: 0.85 vs. 0.61 ms | faster than `step`, but computing the element count reads worse than `while` and is slower |
| `(offset...n).step(period) { }` | part 2: 1.53 ms | the slowest of the block variants |
| `1.upto(n) { |p| return p if fits?(…) }` instead of `find` | part 1: 1.01 vs. 1.21 ms, part 2: 0.27 vs. 0.28 ms | `find` says exactly what we do |
| shortcut "at most one colour → 1" (`barcode.delete("?").squeeze.size <= 1`) | part 1: 2.21 vs. 2.11 ms (with `tally`) | helped without `tally` (3.77 → 3.25 ms), not with it: few distinct codes have a single colour |
| do not try `p` = length (`(1...n).find { … } \|\| n`) | part 1: 2.09 vs. 2.11 ms | within noise |
| `each_line(chomp: true).tally` instead of `split.tally` | 2.11 vs. 2.11 ms | the same, and it must handle empty lines |
| checking the valid period by columns (`each_slice(p)` + `transpose` + `uniq`) behind a 4-class filter | part 2: 2.68 ms (vs. 3.80 ms for the then version by classes with enumerators) | allocates an array for every row and column; after the switch to `while` it no longer makes sense |

Considered, not tried: all "bad shifts" (distances of two different known colours) via bit masks in
an `Integer` (a bignum as wide as the code) and a sieve over multiples. In C it would run fast, but
Spinel does not support bignums (see below), and the search by classes already inspects few
positions, so there is little left to save.

### Fast twins (removed 2026-12-19)

From 2026-12-09 `part_one_fast` / `part_two_fast` searched with two `while` loops
(`min_period_fast`, `fits_fast?`) instead of `find` and `period.times`, sharing `one_color?`:
2.2× faster in part 1 and 1.7–1.8× in part 2. The likely cause (not verified in YJIT): `find` and
`upto` call the block from C, and `return` from a block is a non-local return; a `while` loop has
neither. The readability review of 2026-12-12 kept them for that gain; the same-algorithm
benchmark removed them.

### Readability review (2026-12-12)

**Rejected: a lower bound for the period.** One external solution starts the search at the
number of distinct known colours (every residue class holds at most one colour, so there are at
least that many classes). It does not make the code clearer: it needs another expression
(distinct colours of the code) and a guard, because a code with no known colour (`"???"`) would
start at 0 and `fits?(barcode, 0)` is vacuously true, returning 0 instead of 1. It could not help
much either: there are only six colours, so it can only skip periods 1–5, a handful of the
periods part 2 rejects. Not measured, because it fails the readability test first.

## Tests

*Since 2026-12-19 also `test_rejects_unknown_characters`; `min_period_fast` is gone from the single-barcode checks.*

`bundle exec rake test TEST=test/day04_test.rb`. The tests run for the naive and the optimised
version:

- puzzle examples: part 1 → 16 (`data/examples/04.txt`), part 2 → 16 (`data/examples/04-2.txt`);
- periods of individual codes from the puzzle and `r`, `rr`, `rg` (`min_period` and
  `min_period_naive`);
- the multiples trap: `r?g` → 3 and `r` + 98× `?` + `g` → 2 (the only conflicting distance is 99,
  so all its divisors fail);
- part 2 with a period across line breaks;
- empty document: part 1 → 0, part 2 → `nil` (also for nothing but empty lines);
- empty lines, `\r\n` and a missing trailing `\n`;
- 300 random documents (`Random.new(2026)`, 1–6 colours, 0–100 % `?`, codes of 1–12 characters):
  optimised = naive in both parts;
- 200 **periodic** documents (`Random.new(4)`): a random base of length 1, 3, 10 or 37 repeated up
  to 300 positions, 70 % of the positions overwritten with `?`, chopped into lines of 1–8
  characters. In part 2 the random documents mostly have a period shorter than the full length
  (265 of 300), but only slightly; here the answer is small (the test checks that it is at most the
  base length), so the search has to reject many periods before it accepts one. Both versions of
  both parts must agree (`assert_versions_agree`).

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

`bundle exec rake 'profile[4]'`. (`bin/profile` does not print the stackprof table; printed via
`bundle exec stackprof tmp/stackprof-04-partP.dump --text`.) Measured before 2026-12-19, so
part 1 still with `tally`:

- Part 1 (wall clock): `one_color?` 21 %, `Enumerable#find` 15 %, GC (sweeping) 11 %, `tally`
  9 %, `sum` 8 %, `fits?` 8 %, `String#split` 7 %. The time is spread over per-code overhead
  (the codes are short). memory_profiler: 409 kB: one string per line from `split`, a range
  `(1..n)` per distinct code, the `[code, count]` pairs and the hash from `tally`. Retained 0 B.
  Without `tally` it is one string and one range per line.
- Part 2: `one_color?` 55 %, `fits?` 14 %, `String#delete` 7 %, `find` 7 %, `Integer#times`
  6 %, GC 4 %. memory_profiler: **2 objects** (the joined code from `delete` and the range `(1..n)`), retained 0 B.

## ActiveSupport

The solution does not use ActiveSupport. So it should go into Spinel without changes.

## Spinel

- No number exceeds 64 bits: the largest values are the code length and the sum of periods. No
  risk of bignums.
- Core used: `String#split`, `#delete`, `#count`, `#getbyte`, `#bytesize`, `#each_char`,
  `Array#sum`, `Range#find`, `Integer#times`, `Enumerator#with_index`, the constants
  `UNKNOWN`, `WHITESPACE`, `NOT_IN_A_BARCODE`, `while`. No `send`, `eval` or `Data`.
- The optimisations above are measured for CRuby + YJIT (the "block from C" vs. "block in Ruby"
  difference). In Spinel, which compiles everything to native code, the variants may come out
  differently.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`docs/benchmarks.md`](../../docs/benchmarks.md), including a comparison with Rust.

Those numbers predate the shared reference algorithm of 2026-12-19 (see above), so they describe
removed code where the two differ.

## Spinel: compiling

Day 4 was the only one that compiled with Spinel only after a change: `tally.sum { |barcode, count| ... }`
hit a bug in C code generation in Spinel f7e6711777 (2026-12-09), so part 1 used
`|(barcode, count)|`, which means the same in CRuby. Spinel 83f314c0a8 (2026-12-12) has the
bug fixed, so on 2026-12-13 we moved CI to that commit and removed the workaround (and since
2026-12-19 part 1 has no `tally` at all). The naive part 2 is 10× slower in Spinel than in
CRuby, because `each_char.with_index.all?` first builds a full array of characters there.
Details and measurements are in [`spinel.md`](spinel.md).
