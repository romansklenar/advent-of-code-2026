# Day 4: Perilous Pier (Go)

Solution: [`day04/day04.go`](../day04/day04.go) · tests and benchmarks:
[`day04/day04_test.go`](../day04/day04_test.go) · other languages:
[Rust](../../rust/docs/day04.md), [Ruby](../../ruby/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A barcode is a string over six colours (`roygbv`) with `?` where the colour is unreadable. A printer
repeats a list of instructions cyclically until the barcode is long enough, so the question is the
barcode's shortest period `p`: positions with the same remainder mod `p` must not hold two
different known colours (a `?` matches anything). Part one: the sum of the shortest periods of the
barcodes, one per line. Part two: the shortest period of the one barcode that is all lines joined
together. A barcode is a whole line without its surrounding whitespace; blank lines are skipped.
An input without any barcode sums to 0 in part one (an empty sum) and has no answer in part two
(nothing to print, `aoc.ErrNoAnswer`); any other character, whitespace inside a line included, is
malformed (`aoc.ErrInput`).

**Shared contract (2026-12-19).** The class-by-class check below is the reference algorithm of
the same-algorithm benchmark (`../../docs/algorithms.md`), so the algorithm stays. Two contract
details changed to match the other ports: an empty input gives 0 in part one (it had no answer),
and the barcodes are read line by line instead of with `strings.Fields`, so `r g` on one line is
malformed instead of two barcodes.

The trap: a residue class must be compared with its first *known* colour. Comparing with its first
position (which may be a `?`) accepts `?rg` with period 1; comparing only with the neighbour one
period back accepts `r?g` with period 1. In both, `r` and `g` conflict.

## The Go solution

- **Naive** (`PartOneNaive`, `PartTwoNaive`, sharing `periodNaive`): for `p = 1, 2, …` walk the
  barcode left to right with a scratch array of the first known colour per class (`i % p`) and stop
  at the first conflict. A wrong `p` is usually refuted only after `k·p` positions, and the scratch
  array is cleared for every `p`: O(n · answer) per barcode.
- **Optimised** (`PartOne`, `PartTwo`, sharing `period`): the same search over `p`,
  but each candidate is checked **class by class** (`offset, offset + p, offset + 2p, …`): a wrong
  `p` usually conflicts within the first few elements of the first classes, so it costs a handful
  of reads instead of `k·p`; no scratch memory, no modulo. The worst case is still O(n · answer).
  Part two joins the lines in a `strings.Builder` (pre-grown to the input's length; `String()`
  hands over its buffer without a copy, so still one allocation), and part one walks the lines
  with `strings.SplitSeq` without building a slice of them (`strings.FieldsSeq` until the shared
  contract). (An earlier `period` was generic
  over `string | []byte` so that part two could pass a `[]byte`; the builder makes that
  unnecessary at the same speed: 84–95 µs both ways in alternating runs, load ≈ 7.3–8.7.)

For part one the barcodes are short, so both versions cost the same; the optimised one only drops
the allocations. Part two (one long barcode) is where the class-by-class check matters.

## Best variant

The shared reference changed only the input contract (lines instead of whitespace-separated fields, no barcode is an empty sum in part one), not the algorithm, so **best = reference** (`PartOne`/`PartTwo`; no `best.go`). The "best per language" benchmark uses the `optimised` sub-benchmarks.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench -benchmem -count 3`, load average ≈ 20–27 (other agents running in parallel), so
**provisional**:

| Version | Part one | Part two | Memory (one / two) | Allocations |
|---|---|---|---|---|
| naive | 107–140 µs | 1.23–1.34 ms | 66 kB / 106 kB | 1 / 3 |
| **optimised** | **107–110 µs** | **104–109 µs** | 0 / 25 kB | 0 / 1 |

Steps and rejected attempts:

- The very first naive version had a different parser: it kept the lines from `strings.Lines`
  and checked characters with `strings.ContainsRune`: 408 µs / 2.39 ms (a separate run, load
  ≈ 7). Moving the parser to `strings.Fields` + a `[256]bool` table (shared by both versions)
  brought the naive part one to ≈ 90 µs in the next run.
- A profile of that naive part two: 73 % of the samples in the left-to-right check and 11 % in
  `memclr` (clearing the scratch array for each `p`), so the scan length, not the clearing, was the
  cost; hence the class-by-class order.
- Considered, not built: the conflict distances of all pairs of known colours via FFT
  autocorrelation (`|F_known|² − Σ_colour |F_colour|²`), then for each `p` check its multiples:
  O(n log n) guaranteed. With the class-by-class check already at ≈ 0.1 ms, of which the search
  is only about a quarter (see below), it would not pay off.

After the shared contract (lines instead of `strings.Fields`), old and new test binaries run alternately on 2026-12-19 (`-bench /optimised -count 3`, two rounds), load average 14 falling to 4 while other agents worked, so **provisional**: part one
71–79 µs (93–96 µs with `strings.FieldsSeq`), part two 98–107 µs (86–92 µs before), allocations
unchanged. Splitting on `\n` and trimming each line is cheaper than `FieldsSeq`'s whitespace
scan for the many short barcodes of part one; part two pays the trim on every line before joining.

For comparison: Rust ≈ 44–56 µs / 24.7 µs, Ruby + YJIT 1.20 ms / 0.30 ms (final), 542 µs / 170 µs
(its `_fast` variants), from their docs.

## Profiling

Profiles of the optimised benchmarks (`go test ./day04 -bench /optimised -cpuprofile …
-memprofile …`, the same as `make profile DAY=04` but written to a temporary directory, since other
agents profile in the same tree): flat, `strings.FieldsSeq` (splitting into lines) holds about
33 % of the CPU samples, `validate` 12 % and the period search (`fitsByClass`, then
still generic, both instantiations) about 25 %; the rest is the loops around them and the runtime. (Cumulatively
`FieldsSeq` shows 73 %, because the loop body runs inside its iterator.) The heap profile: 99 %
of the allocated bytes are part two's joined barcode. So splitting and checking the input cost
more than the search itself.

## Tests

`go test ./day04 -v`: both examples from `data/examples` (part one and part two), the six example
barcodes from the statement one by one (both parts), the `?` trap (`?rg` → 2, `r?g` → 3,
`r?r?g` → 3, `?r?r` → 1), inputs where the parts differ (joined lines), blank lines, surrounding
whitespace and `\r\n`, empty input (0 in part one, `ErrNoAnswer` in part two), other characters
rejected (whitespace inside a line too), 300 random inputs
(1–20 lines of 1–12 characters, small palettes, many `?`) where the optimised versions must agree
with the naive ones, and the accepted answers on the real input (skipped without it). Breaking the
optimised check so that a `?` can become a class's representative turns the tests red.

Integer range: a period is at most the barcode's length and part one sums at most the input's
length, so `int` (64-bit) is far from its limit.
