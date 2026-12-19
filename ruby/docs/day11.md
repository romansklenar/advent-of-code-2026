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

Our input has a couple of hundred lines, about half of them with a condition, and large
constants and thresholds. The example has 12 lines, answers 3,545 and 40.

## Shared reference algorithm (2026-12-19)

`part_two` is the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)),
from the Go port: **forward boundary deltas.** Every instruction changes |acc| by at most
|constant|, so only inputs within `bound` = 2026 + Σ|constant| of 0 can end on 2026. The count of
inputs reaching each value is kept as a list of `Change`s (from value `at` upwards, `inputs` more
or fewer), starting with a step up at −bound and a step down after +bound. Each instruction moves
the changes on the side where it runs (a shift moves them, a mirror reflects them and flips the
sign); a condition cuts the count at its boundary, which one extra pair of changes (one moved,
one not) makes up for. The list grows by at most two per condition, is never sorted or merged,
and its length does not depend on how fragmented the set of inputs gets. The answer is the count
at 2026.

- **Removed:** the backward version over sorted ranges (`preimage`, `up_to`, `from`,
  `side_by_side`) and its `part_two_fast` twin with flat bounds and a `Frame`. The naive
  backward version (undo every range, sort, merge) stays as the independent oracle.
- **No 64-bit bounds:** where the other ports' checked arithmetic refuses a number in the
  program, a value in part one, the bound or a moved change beyond 64 bits, Ruby computes
  exactly (a short-lived `Int64.check` was removed the same day, user decision).

Timing: our own warm loop under CRuby + YJIT, one process per run, before and after on the same day, load average 3.4–4.2 with other agents running, so provisional: part 1 0.10 → 0.11 ms, part 2 25 → 0.84 ms.

## Best variant

None: the best is the reference (`part_one` / `part_two`). The forward boundary deltas beat
everything this port had before: re-measured 2026-12-19 (our own warm loop, alternating in one
process, load average ≈ 4), part 2 0.59 ms against 3.1 ms for the old `part_two_fast` and 22 ms for
the old `part_two`; part 1 did not change.

## The Ruby solution

*This section describes the current code: part one, the shared `Instruction`, and the naive backward version kept as the oracle; part two is described in the section above.*

An `Instruction` holds `mirror`, `constant` and the condition as a **cut**: the condition
splits the integers into a lower half-line `..cut` and an upper one `cut + 1..`, and `side`
says on which one the instruction runs (`acc < Y` runs on `..Y-1`, `acc > Y` on `Y+1..`). It
knows how to `run`, `apply`, `undo` and `move` (a change of count, for part two) itself. Parsing
is one regular expression per line (`Instruction.parse`); a line that does not match raises
`ArgumentError`.

**Part 1** is a fold: `program(input).reduce(2026) { |acc, instruction| instruction.run(acc) }`.
O(n) for n lines. It has only one version: the first straightforward fold is already the final
one, and the run itself is a few percent of the time (the rest is parsing), so there is no
`part_one_naive`.

**Part 2** (forward boundary deltas, see above) is O(n · c) for n lines and a list of c ≤ 2 +
2 · (conditions) changes: every step walks the whole list once.

**The naive version** (`part_two_naive`) runs the program backwards on *sets* of integers, kept
as a sorted list of disjoint, non-adjacent ranges and starting from `[2026..2026]`. On the
half-line where an instruction runs it is a bijection (a shift or a mirror); elsewhere it is the
identity. So every range of the set splits into at most two pieces (`preimage_pieces`): where the
instruction runs, the range undone and clipped to that half-line; where it does not, the range
itself clipped to the other half-line. The pieces are sorted and touching ones merged
(`normalise`). The answer is the sum of the range sizes. It is always finite: every step at most
doubles the number of preimages of a value. (Also, `|acc|` changes by at most `|X|` per line, so
every answer lies within 2026 + Σ|X| of zero; the forward version starts from that window, and
the tests use it for a brute-force count.)

## Versions and measurements

Ruby 4.0.10, YJIT, benchmark-ips (`rake 'bench[11]'`), real input, 2026-12-12, load average
7–19, so provisional.

| Version | Part 2 | |
|---|---|---|
| first attempt: undo every range, no merging | did not finish in 120 s | the pieces multiply at every condition |
| **naive** (`part_two_naive`): undo every range into ≤ 2 pieces, `sort_by` + merge touching ranges | 97–121 ms | |
| backward, concatenation instead of sort + merge (Ranges): `part_two` 2026-12-12 to 12-19 | 24–31 ms | |
| backward, flat bounds + frame: `part_two_fast` until 2026-12-19 | 3.1–3.3 ms | |
| **forward boundary deltas** (`part_two` since 2026-12-19) | about 0.84 ms (own warm loop, see above) | |

Part 1: 102–104 µs (123 µs under load 19).

**The backward range versions (removed 2026-12-19).** They ran backwards like the naive version,
but without sorting: the two half-lines meet at the cut and do not overlap, so the preimage of a
sorted list is one sorted list up to the cut followed by the other from `cut + 1` on, with at most
one pair of ranges to join at the seam (`preimage`, `up_to`, `from`, `side_by_side`). That made
each step O(m) for m ranges instead of O(m log m), 4× faster than the naive version. The fast
twin added two ideas: flat Integer bounds instead of Range objects (no allocation per range,
3.6×), and a `Frame` (`value = sign · stored + offset`) so that an unconditional line only updated
the frame in O(1) instead of moving every range (about 2×). Together 3.2 ms, 8× the readable
backward version. Merging is what made the backward pass feasible at all, but the set still
fragments into tens of thousands of ranges near the top of the program; the forward version's
list does not depend on that, which is why it is another 30× faster than the readable backward
version, and it is the shared reference.

From the readability pass of 2026-12-12 (when the readable version lost its `Frame`, 2.1–2.3×
slower, because `Frame#translate` was the most error-prone piece): **raul-glezz's interval
formulation** (`Day_11_Sprawling_Warehouse/sprawling_warehouse.rb`, lines 39–42 and 58–69: a
condition as `[runs_on, stays_on]` intervals with ±∞ ends and one `clip` helper) was considered
for `preimage_pieces`. Ours already is one `clip(range, low, high)` with nil for "no limit", and
the `case side` names both half-lines; infinite ends would bring Floats (`Float::INFINITY`) or
beginless/endless Ranges into Integer code that Spinel compiles, and neither is verified there.
Not adopted.

Rejected:
- **Faster parsing for part 1** (parsing is ~75 % of part 1): one `scan` over the whole input
  with a guard that every non-blank line matched was only 8 % faster than a regexp per line
  (`input.split("\n")` + `filter_map`: 4 %), and a plain `scan` would silently skip a malformed
  line. Not worth it; the main version reads `input.lines.map(&:strip).reject(&:empty?)`
  (same speed as `each_line` + `filter_map`).
- **`sum { it.end - it.begin + 1 }` instead of `sum(&:size)`** (naive): same speed within error
  (`sum(&:count)` is 1.2× slower: it iterates).

## Tests

*Since 2026-12-19 the tests of the removed helpers (clipping, `side_by_side`, flat bounds, `Frame`) are gone; new is `test_numbers_beyond_64_bits_are_exact`. The brute-force and naive comparisons check the forward version.*

`bundle exec rake test TEST=test/day11_test.rb`. Each test of a part runs both versions (naive
and optimised):

- the example: 3,545 and 40; the 40 locations listed in the puzzle are exactly the brute-force
  preimages in −20,000..20,000;
- the single instructions described in the puzzle text (11 → 8, 8 → 85, the condition at 100,
  both comparison directions);
- an empty program (2026 and 1); programs with zero, one and two preimages (zero is a valid
  answer, not nil); two ranges that meet at a cut;
- blank lines, CRLF and spaces around lines;
- malformed lines raise `ArgumentError` in both parts: `acc - 5`, `5 + acc`, `<=`, `==`, a
  missing threshold, a non-number, `+=`, trailing junk, another register; numbers beyond 64
  bits give exact answers in both parts (a shift, a mirror, a conditional mirror with two
  inputs, and both versions agreeing on two such conditions);
- 200 random programs (`Random.new(11)`, 1–10 lines, small constants, thresholds near ±2026 so
  the conditions really split): both versions must equal a brute-force count over the window
  2026 + Σ|X|; the counts cover 0 to 4, so it is not a test of always-one;
- 20 random programs of 60 lines with constants up to 10¹² (`Random.new(2026)`): both versions
  agree.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

`bundle exec rake 'profile[11]'` (stackprof, wall clock), last run on 2026-12-12:

- part 1: `Regexp#match` 34 %, `MatchData#captures` 11 %, `Integer()` 6 %, GC 17 %; the run
  itself is a few percent. memory_profiler: 127 kB (lines, match data, instructions), retained 0.
- part 2 was then the backward range version (mostly creating Ranges); the naive version
  allocates 63 MB (the piece arrays from `flat_map` and the sort). The forward version has not
  been profiled; it allocates two `Change`s per condition.

## ActiveSupport

None. Everything used is core Ruby (`reduce`, `reverse_each`, `sum`, `sort_by`,
`each_with_object`, `Struct`), so the shim question does not arise.

## Spinel: verified

`rake 'spinel:check[11]'` passed on 2026-12-12, on the backward version: the day compiled with
Spinel and gave CRuby's answers on the real input and the example. Plain classes with
`attr_reader`, a class method (`Instruction.parse`), Ranges, `bsearch_index`, optional regexp
groups (nil captures) and symbols all compiled unchanged.

**Overflow:** on our input every value stays far below 2⁶³. Numbers beyond that turn into
Bignums in CRuby (exact answers); the Spinel binary would stop with a `RangeError`.

**One change, for speed rather than correctness:** the naive version first took **4.09 s** in
Spinel against 97 ms in CRuby. A microbenchmark found the cause: in Spinel the cost of
`Array#any?` without a block grows with the size of the array (apparently a scan of the whole
array, whereas CRuby stops at the first truthy element). `normalise` called `merged.any?` for
every range, so the merge became quadratic; it now checks `merged.last` for nil, which reads just
as well. After that the naive part 2 took 71 ms in Spinel (1.3× faster than CRuby); part 1 is
slower in Spinel (127 vs. 103 µs), as it is all regular expressions. The removed fast twin was
5× faster in Spinel than in CRuby (0.6 vs. 3.1 ms).

## Sequential re-measurement

The numbers above were taken while other agents were running. The valid ones (2026-12-12, days
10–12 one after another, including CRuby + YJIT vs. Spinel) are in [`docs/benchmarks.md`](../../docs/benchmarks.md)
and [`spinel.md`](spinel.md). That re-measurement predates the readability pass and the shared
reference: its `part_two` (10.8 ms, with the frame) and `part_two_fast` rows are of removed
backward versions.
