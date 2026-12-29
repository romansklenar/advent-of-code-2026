# Day 11: Sprawling Warehouse (Ruby)

Solution: [`lib/advent_of_code/day11.rb`](../lib/advent_of_code/day11.rb) · tests:
[`test/day11_test.rb`](../test/day11_test.rb) · benchmark: [`bench/day11.rb`](../bench/day11.rb) · other
languages: [Rust](../../rust/docs/day11.md), [Go](../../go/docs/day11.md),
[Swift](../../swift/docs/day11.md), [Kotlin](../../kotlin/docs/day11.md),
[Python](../../python/docs/day11.md), [Elixir](../../elixir/docs/day11.md),
[Elm](../../elm/docs/day11.md), [Rattle](../../rattle/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a machine with one register, the accumulator. Each line either adds a
constant to it (`acc = acc + X`) or replaces it with a constant minus itself (`acc = X - acc`),
and may carry a condition (`if acc < Y` or `if acc > Y`): the line only does something when the
condition holds. Part 1: start with 2026, run every line once from top to bottom, report the
result. Part 2: count every integer, negative ones included, that the program turns into 2026.

Contract: one instruction per line; blank lines, surrounding spaces and CRLF are ignored; any
other line raises `ArgumentError`. Zero preimages is a valid answer (0, not nil). Ruby computes
exactly: where the other ports' checked arithmetic refuses a number beyond 64 bits, CRuby goes on
with Bignums (user decision, 2026-12-19).

## Algorithm

Part 1 is a fold over the program, O(n) for n lines; parsing dominates it.

Part 2 is the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), from
the Go port: **forward boundary deltas.** Every instruction moves |acc| by at most |constant|, so
only inputs within 2026 + Σ|constant| of 0 can end on 2026. The number of inputs reaching each
value is kept as a list of changes of count, starting with that window counted once, and the
program runs forwards on it: an instruction moves the changes on the side where it runs (a shift
moves them, a mirror reflects them and flips their sign); a condition cuts the count at its
boundary, which one extra pair of changes makes up for. The list grows by at most two per
condition and is never sorted or merged, so its length does not depend on how fragmented the set
of inputs gets. The answer is the count at 2026. O(n · c) for c ≤ 2 + 2 · (conditions) changes.

## Best variant

None: the reference is the fastest this port has had. Re-measured 2026-12-19 (our own warm loop,
alternating in one process, load average ≈ 4): part 2 0.59 ms against 3.1 ms for the removed
`part_two_fast` and 22 ms for the removed backward `part_two`.

## Naive version

Part two only (part one's fold is already the plain version). `part_two_naive` runs the program
backwards on sets of integers, kept as sorted lists of disjoint ranges starting from `[2026..2026]`:
on its half-line an instruction is a bijection, elsewhere the identity, so every range undoes into
at most two pieces (`preimage_pieces`); the pieces are sorted and touching ones merged
(`normalise`). The answer is the total size.

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | – | 208.8 µs | – |
| 2 | 190.62 ms | 956.8 µs | – |

Part 2's reference is 199× faster than the naive version; part 1 has no naive twin.

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, YJIT, benchmark-ips (`rake 'bench[11]'`), real input, 2026-12-12, load average 7–19,
so provisional.

| Version | Part 2 |
|---|---|
| first attempt: undo every range, no merging | did not finish in 120 s |
| naive: undo every range into ≤ 2 pieces, `sort_by` + merge | 97–121 ms |
| backward, two sorted halves concatenated at the cut instead of sort + merge (removed) | 24–31 ms |
| backward, flat Integer bounds + an O(1) frame for unconditional lines: `part_two_fast` (removed) | 3.1–3.3 ms |
| forward boundary deltas (`part_two` since 2026-12-19; own warm loop, load 3.4–4.2) | about 0.84 ms |

Part 1: 102–104 µs. The backward versions had to follow a set that fragments into tens of
thousands of ranges near the top of the program; the forward list does not, which is why it
replaced them as the shared reference.

Rejected:
- **Intervals with ±∞ ends** (raul-glezz's formulation) for `preimage_pieces`: our `clip` with nil
  for "no limit" is as short, and infinite ends would bring Floats or beginless/endless Ranges into
  code Spinel compiles.
- **Faster parsing for part 1** (parsing is ~75 % of it): one guarded `scan` over the whole input
  was 8 % faster, `split("\n")` + `filter_map` 4 %; not worth it, and a plain `scan` would skip a
  malformed line silently.
- **`sum { it.end - it.begin + 1 }`** instead of `sum(&:size)` (naive): same speed.

## Tests

`test/day11_test.rb`: the example, including the 40 locations the puzzle lists; the single
instructions the puzzle describes; empty programs and programs with zero, one and two preimages;
blank lines, CRLF and spaces; malformed lines in both parts; numbers beyond 64 bits (exact); 200
random small programs (`Random.new(11)`) against a brute-force count over the window
2026 + Σ|X|, with counts from 0 to 4; and 20 random long programs where reference and naive agree.

## Spinel

`rake 'spinel:check[11]'` passed on 2026-12-12, on the removed backward version; again on the
current code in the 2026-12-19 run of [`../../docs/benchmarks.md`](../../docs/benchmarks.md), which
checks the answers. An `Array#any?` slowdown seen during development (the naive part 2 took 4.09 s
instead of 71 ms; not reproduced later, see [`spinel.md`](spinel.md)) is why `normalise` checks
`merged.last` for nil. Values beyond 2⁶³ stop the Spinel binary with a `RangeError`, where CRuby is
exact.
