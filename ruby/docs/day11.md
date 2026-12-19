# Day 11: Sprawling Warehouse (Ruby)

Solution: [`lib/advent_of_code/day11.rb`](../lib/advent_of_code/day11.rb) ·
tests: [`test/day11_test.rb`](../test/day11_test.rb) · benchmark: [`bench/day11.rb`](../bench/day11.rb) ·
Rust version: [`rust/docs/day11.md`](../../rust/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a machine with one register, the accumulator. Each line either adds a
constant to it (`acc = acc + X`) or replaces it with a constant minus itself (`acc = X - acc`),
and may carry a condition (`if acc < Y` or `if acc > Y`): the line only does something when the
condition holds. Part 1: start with 2026, run every line once from top to bottom, report the
result. Part 2: count every integer, negative ones included, that the program turns into 2026.

Our input has 185 lines: 93 with a condition, 73 of the mirror form `X - acc`. Constants and
thresholds have up to 14 digits (below 2⁴⁶). The example has 12 lines, answers 3,545 and 40.

## The Ruby solution

An `Instruction` holds `mirror`, `constant` and the condition as a **cut**: the condition
splits the integers into a lower half-line `..cut` and an upper one `cut + 1..`, and `side`
says on which one the instruction runs (`acc < Y` runs on `..Y-1`, `acc > Y` on `Y+1..`). It
knows how to `run`, `apply` and `undo` itself. Parsing is one regular expression per line
(`Instruction.parse`); a line that does not match raises `ArgumentError`.

**Part 1** is a fold: `program(input).reduce(2026) { |acc, instruction| instruction.run(acc) }`.
O(n) for n lines.

**Part 2** runs the program backwards on *sets* of integers, kept as a sorted list of disjoint,
non-adjacent ranges and starting from `[2026..2026]`. On the half-line where an instruction
runs it is a bijection (a shift or a mirror); elsewhere it is the identity. So the values that
end up in a set `T` are

- where it runs: `T` undone (shifted back, or mirrored), clipped to that half-line;
- where it does not: `T` itself, clipped to the other half-line.

Because the two half-lines meet at the cut and do not overlap, the result is simply *one sorted
list up to the cut, followed by the other from `cut + 1` on*. No sorting and no merging is
needed, except for one possible pair of ranges touching at the seam (`side_by_side`). Clipping a
sorted list is a `bsearch_index` and `first`/`drop`. A mirror reverses the order of the list,
a shift keeps it.

The answer is the sum of the range sizes. It is always finite: every step at most doubles the
number of preimages of a value. (Also, `|acc|` changes by at most `|X|` per line, so every
answer lies within 2026 + Σ|X| of zero; the tests use that as a brute-force window.)

An unconditional line is the same step without the clipping: `preimage` returns the undone
list (`undo_all`), so `part_two` is one `reduce` over the reversed program, the same shape as
the naive version.

**The fast twin does not move the ranges for unconditional lines** (the `Frame`, used only by
`part_two_fast` since 2026-12-12). Half of the lines have no
condition and only shift or mirror the whole set, which keeps it sorted and disjoint. So the
fast version stores the bounds in a frame, `value = sign * stored + offset`, and such a line only updates
`sign`/`offset` in O(1). A conditional line is translated into stored coordinates
(`Frame#translate`), where it is again a shift (by `s·c`) or a mirror (at `s·(c − 2o)`) on a
half-line; with `s = −1` the two half-lines swap. Range sizes do not depend on the frame, so the
count needs no final conversion.

**Complexity:** O(Σ m_k) where m_k is the number of ranges at step k (the naive version:
O(Σ m_k log m_k); the fast one with its frame: O(n + Σ m_k) over the conditional steps only). The final list has **74,860 ranges**; the set stays a single
range for the last ~115 lines (counted backwards) and only fragments near the top of the program.

## Versions and measurements

Ruby 4.0.10, YJIT, benchmark-ips (`rake 'bench[11]'`), real input. **Provisional:** measured on
2026-12-12 while other agents were working in parallel, load average 7–19 (`uptime`); decisions
were made from runs of the variants right after each other. The lead re-measures later.

| Version | Part 2 | |
|---|---|---|
| first attempt: undo every range, no merging | did not finish in 120 s | the pieces multiply at every condition |
| **naive** (`part_two_naive`): undo every range into ≤ 2 pieces, `sort_by` + merge touching ranges | 97–121 ms | |
| concatenation instead of sort + merge (Ranges): **`part_two` since 2026-12-12** | 25–31 ms | O(m) per step, no sort |
| + frame for unconditional lines (`part_two` until 2026-12-12) | 11.2–11.5 ms | 8.7× vs. naive |
| flat array of bounds instead of Range objects, no frame | 5.9–7.3 ms | |
| **fast** (`part_two_fast`): flat bounds + frame | **3.1–3.2 ms** | 3.6× vs. Ranges + frame, about 8× vs. today's `part_two`, 31× vs. naive |

Part 1: 102–104 µs (123 µs under load 19). It has only one version: the first straightforward
fold is already the final one, and the run itself is a few percent of the time (the rest is
parsing, see the rejected parser ideas below), so there is no `part_one_naive` or `_fast` twin.

Why:
- **Merging is what makes the backward pass feasible.** Without it the pieces of neighbouring
  ranges are never rejoined, and their number grows with every condition. With it the list
  peaks at 74,860 ranges.
- **Sorting was unnecessary**: the two halves are already sorted and lie on opposite sides of
  the cut. The Rust version merges two sorted lists; here even that is not needed, the lists are
  concatenated and at most one pair is joined at the seam.
- **The frame halves the work** (now only in the fast twin, see "Readability pass"). Counted over the whole run, the lists hold 347k ranges at the
  start of a step, 173k of them at unconditional steps. Those cost a full `map` (allocating a new
  Range each) before; now nothing. Ranges + frame was 2.2× faster than Ranges alone, flat
  bounds + frame 1.7–1.8× faster than flat bounds alone.
- **Flat bounds instead of Ranges** (`[first0, last0, first1, last1, ...]`): undoing a step is
  `map { it - c }` (or `map { c - it }.reverse!`, which also swaps every pair back into
  `first, last`) over Integers, which allocates no objects; an odd index from `bsearch_index`
  means "the cut falls inside a range". 3.6× faster, but the pairs are only implicit, so it is
  the `_fast` twin and the Range version stays the main one.

### Readability pass (2026-12-12)

The user's rule since 2026-12-12: readability mostly outweighs speed; a `_fast` twin stays only
for a substantial measured gain.

- **`part_two` lost the `Frame`.** The frame was the most error-prone piece of the readable
  version: `Frame#translate` has to get the sign, the doubled offset of a mirror and the swap of
  the half-lines with `s = −1` right, and needs its own randomised test. Without it `part_two` is
  `reverse_each.reduce` over `preimage`, exactly like the naive version, and `preimage` gained an
  `else ran` branch for unconditional lines. Raced in one process against the old code (two runs,
  load average 10–16, provisional): **11.3–11.5 → 24.1–26.3 ms** (2.1–2.3× slower), still 4.1×
  faster than the naive version in the same run (98 ms); the key idea, concatenating the two
  half-lines, is intact. In Spinel, old and new binaries built in the same session: 5.7–5.8 →
  10.0–10.2 ms.
- **`part_two_fast` stays**, now with both speed ideas (flat bounds and the frame): 3.26 ms in the
  same run, about 8× faster than the new `part_two`; in Spinel 0.61 ms, about 16× faster than the
  new `part_two` there (9.5× than the old one). (`spinel.md`'s "5.4×" for this variant is CRuby
  fast over Spinel fast, not fast over optimised.)
  That is a substantial gain, so it keeps its place; the `Frame` class moved next to it, labelled
  "only for part_two_fast". Its timing is unchanged (3.28 → 3.26 ms).
- **raul-glezz's interval formulation** (`Day_11_Sprawling_Warehouse/sprawling_warehouse.rb`,
  lines 39–42 and 58–69: a condition as `[runs_on, stays_on]` intervals with ±∞ ends and one
  `clip` helper) was considered for `preimage_pieces`. Ours already is one `clip(range, low, high)`
  with nil for "no limit", and the `case side` names both half-lines; infinite ends would bring
  Floats (`Float::INFINITY`) or beginless/endless Ranges into Integer code that Spinel compiles,
  and neither is verified there. Not adopted.
- Solution file: 249 → 247 lines (the frame-free `part_two` is shorter; the fast twin's comments
  grew to explain the frame now that only it uses one).

Rejected:
- **Clip before undoing** (undo only the part of the list that lands on the running half-line,
  found by mapping the half-line forwards): it saves a third of the `map` work at conditional
  steps, but measured 4.65 ms vs. 3.20 ms (1.45× *slower*) in the fast version. We did not dig
  into the cause; a likely one is that `first`/`drop` return slices sharing the original buffer,
  so `map!` on such a slice copies it first, and the extra `bsearch_index` per step. Either way
  the four cases (shift/mirror × lower/upper) read much worse.
- **Faster parsing for part 1** (parsing is ~75 % of part 1): one `scan` over the whole input
  with a guard that every non-blank line matched was only 8 % faster than a regexp per line
  (`input.split("\n")` + `filter_map`: 4 %), and a plain `scan` would silently skip a malformed
  line. Not worth it; the main version reads `input.lines.map(&:strip).reject(&:empty?)`
  (same speed as `each_line` + `filter_map`).
- **`sum { it.end - it.begin + 1 }` instead of `sum(&:size)`**: same speed within error
  (`sum(&:count)` is 1.2× slower: it iterates).

## Tests

`bundle exec rake test TEST=test/day11_test.rb` (about 0.4 s). Each test of a part runs every
version (naive, optimised, fast):

- the example: 3,545 and 40; the 40 locations listed in the puzzle are exactly the brute-force
  preimages in −20,000..20,000;
- the single instructions described in the puzzle text (11 → 8, 8 → 85, the condition at 100,
  both comparison directions);
- an empty program (2026 and 1); programs with zero, one and two preimages (zero is a valid
  answer, not nil); two ranges joined at the seam;
- blank lines, CRLF and spaces around lines;
- malformed lines raise `ArgumentError` in both parts: `acc - 5`, `5 + acc`, `<=`, `==`, a
  missing threshold, a non-number, `+=`, trailing junk, another register;
- 200 random programs (`Random.new(11)`, 1–10 lines, small constants, thresholds near ±2026 so
  the conditions really split): every version must equal a brute-force count over the window
  2026 + Σ|X|; the counts cover 0 to 4, so it is not a test of always-one;
- 20 random programs of 60 lines with constants up to 10¹² (`Random.new(2026)`): all versions
  agree.

From a single start value the random programs only produce a few points, so the parts that
handle wide sets are tested directly:

- clipping a hand-written list (`up_to`/`from` and the flat `bounds_up_to`/`bounds_from`) at
  every kind of cut: below everything, on a range start, inside, on a range end, in a gap, above
  everything, and an empty list;
- `side_by_side`/`joined`: ranges that touch at the seam become one, others do not; empty sides;
- 500 single backward steps on random sets of up to 8 ranges of width up to 20, with the cut and
  mirror near them (`Random.new(7)`), a third of them unconditional: `preimage` (and, for the
  conditional ones, `preimage_fast`) give exactly what the naive undo + sort + merge gives;
- 300 random frames (`part_two_fast`) and conditional instructions (`Random.new(3)`): the translated instruction on
  stored values does what the original does on the real values, at the five values around the
  cut and one random value.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

`bundle exec rake 'profile[11]'` (stackprof, wall clock):

- part 1: `Regexp#match` 34 %, `MatchData#captures` 11 %, `Integer()` 6 %, GC 17 %; the run
  itself is a few percent. memory_profiler: 127 kB in 1,485 objects (lines, match data,
  instructions), retained 0.
- part 2 (optimised, measured before the 2026-12-12 readability pass, i.e. with the frame):
  `Instruction#undo_range` 41 % self (creating Ranges), `Array#map` 14 %,
  `Array#sum` + `Range#size` 12 % (the final count over 74,860 ranges), GC 9 %.
  memory_profiler: 7.9 MB in 176,655 objects (mostly Ranges), retained 0.
  For comparison: the naive version allocates 63 MB in 1.29 M objects (the piece arrays from
  `flat_map` and the sort), the fast one 1.7 MB in 2,025 objects (Integer arrays only).

## ActiveSupport

None. Everything used is core Ruby (`reduce`, `reverse_each`, `bsearch_index`, `first`/`drop`,
`sum`, `sort_by`, `each_with_object`), so the shim question does not arise.

## Spinel: verified

`rake 'spinel:check[11]'` passes (2026-12-12): the day compiles with Spinel and gives CRuby's
answers on the real input and the example. Plain classes with `attr_reader`, a class method
(`Instruction.parse`), Ranges, `bsearch_index`, optional regexp groups (nil captures) and
symbols all compiled unchanged.

**Overflow:** none possible on this input. Measured in CRuby: part 1 stays below 2⁴⁵; in part 2
every range bound stays below 2⁴⁷ (−3.57·10¹³ to 1.05·10¹⁴), the frame offsets and translated
constants below 2⁴⁶, and the answer (1.28·10¹⁴) below 2⁴⁷. In general the values are bounded by
about 2026 + 3·Σ|X| + max|Y| (translated mirror constants add 2·offset, translated cuts subtract
the offset from a threshold), far from 2⁶³ for any realistic input.

**One change, for speed rather than correctness:** the naive version first took **4.09 s** in
Spinel against 97 ms in CRuby. A microbenchmark found the cause: in Spinel the cost of
`Array#any?` without a block grows with the size of the array (75,000 calls on an array growing
to 75,000 elements: 1.6 s, while the same loop with `last` takes 0.7 ms), apparently a scan of
the whole array, whereas CRuby stops at the first truthy element. `normalise` called
`merged.any?` for every range, so the merge became quadratic. The code now checks `merged.last` for nil instead (a comment in
`side_by_side` says why), which reads just as well. After that:

| Version | CRuby + YJIT (warm) | Spinel | CRuby / Spinel |
|---|---|---|---|
| part 1 | 103 µs | 127 µs | 0.8× |
| part 2 optimised (with the frame, until 2026-12-12) | 11.3 ms | 6.0 ms | 1.9× |
| part 2 naive | 95.7 ms | 71.1 ms (was 4,091 ms) | 1.3× |
| part 2 fast | 3.2 ms | 0.63 ms | 5.1× |

(`rake 'spinel:bench[11]'`, load average ≈ 8–9, provisional.) After the readability pass the
day was compiled again (a copy of the entry, unchanged): the binary gives CRuby's answers on the
real input and the example; part 2 optimised (now without the frame) took 10.0 ms in Spinel
against 23.7 ms in CRuby, fast 0.61 vs 3.10 ms (load ≈ 8, provisional). As on other days, Spinel gains
most on the `fast` variant (Integer arrays and blocks over Integers), and is slower on part 1,
which is all regular expressions.

## Sequential re-measurement

The numbers above were taken while other agents were running. The valid ones (2026-12-12, days
10–12 one after another, including CRuby + YJIT vs. Spinel) are in [`docs/benchmarks.md`](../../docs/benchmarks.md)
and [`spinel.md`](spinel.md).
That re-measurement predates the readability pass of 2026-12-12: its `part_two` row (10.8 ms)
is the version with the frame; today's `part_two` takes about 25 ms (see "Readability pass").
`part_two_fast` did not change.
