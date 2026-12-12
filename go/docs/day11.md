# Day 11: Sprawling Warehouse (Go)

Solution: [`day11/day11.go`](../day11/day11.go) · tests and benchmarks:
[`day11/day11_test.go`](../day11/day11_test.go) · other languages:
[Rust](../../rust/docs/day11.md), [Ruby](../../ruby/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a machine with a single register `acc`. Every line either adds a
constant (`acc = acc + X`) or subtracts the register from a constant (`acc = X - acc`), and may be
guarded by `if acc < Y` or `if acc > Y` (strict; the line is skipped when the guard fails). Part
one: run the program from `acc = 2026` and report the result. Part two: count every integer
(negative ones too) that the program turns into 2026.

Input policy: a line that does not fit the grammar, or a number that is not an `int`, is malformed
(`aoc.ErrInput`). An empty program is the identity (2026, and exactly one preimage), as in the Ruby
version. Zero preimages is a valid answer, so there is no `aoc.ErrNoAnswer` on this day.

## The Go solution

Parsing splits each line with `strings.Fields` and checks every fixed word (`acc`, `=`, `+`/`-`,
`if`, `<`/`>`); an instruction is `{flip, x, cond, y}`.

**Part one** is a direct simulation, O(n) for n instructions. There is only `PartOne` (no
`PartOneNaive`): at 16 µs, most of it parsing, there is nothing worth a second version, and a
"naive" alias of the same function would make the agreement checks compare it with itself.

**Part two.** Each instruction changes `|acc|` by at most `|X|`, so `|f(x)| ≥ |x| − Σ|X|` and every
preimage of 2026 lies in `|x| ≤ 2026 + Σ|X|`: the answer is finite.

- **Naive** (`PartTwoNaive`): run the program on every `x` in that window. Exact, but the window is
  2 × 1.9 · 10¹⁴ wide on our input, so the naive version refuses windows above 10⁷
  (`errTooLarge`, wrapping `aoc.ErrUnsupported`). It is the reference on the example and on small random programs.
- **Optimised** (`PartTwo`, `countPreimages`): instead of following inputs, follow *how many inputs
  reach each `acc` value*. That count is a step function of `acc`, kept as a sorted list of
  `span{lo, hi, count}`; at the start every integer is reached once, one span from −∞ to +∞
  (`math.MinInt`/`MaxInt` stand for the infinities; the parser refuses them and their neighbours, so
  a guard's `y ± 1` stays finite). For each
  instruction, every span is cut at the guard (`span.cut`) into the part where the line runs and
  the part where it is skipped (either may be empty). The running part is shifted (`+X`) or mirrored (`X − acc`, which also swaps the
  infinities). Then `overlay` adds the two step functions with a sweep over the span ends
  (+count where a span starts, −count after it ends) and merges equal neighbours. The answer is the
  count of the span that holds 2026.

  An instruction adds at most two span boundaries (its guard and the guard's mirror image), so the
  list stays short: at most **132 spans** on our input, 37 at the end. That gives O(n · m log m)
  with m ≤ 132, roughly 0.5 ms. The shifts, the mirror images and the counts are overflow-checked
  (`aoc.Add`/`aoc.Sub`, failing with `aoc.ErrOverflow`).

  This differs from the Rust and Ruby solutions. They go *backwards* from {2026}: the preimage of a
  set of intervals is again a set of intervals, and they sum the lengths at the end. That set
  ends up as 74,860 intervals (Rust docs). Going forwards with counts never has to list the
  preimages, only how many land on each value, so the list stays about 500× shorter.

### Rejected attempts

Both were measured on the real input with a throwaway test before the span version existed:

- **Forward pieces of inputs.** Split the integer line into intervals of `x` on which the program
  so far is `acc = ±x + c`, and split again at every guard. Each final piece holds at most one
  preimage, so there are at least as many pieces as preimages, far too many to list. Measured: 28 pieces after
  10 instructions, 4,236 after 50, 1.3 million after 77 of 185, even with neighbours merged.
  Stopped there.
- **Backward sets of points.** Start from {2026} and undo each instruction (≤ 2 preimages per
  value). 1,024 points 35 lines from the end, 5.7 million after 85 lines, 10.5 million after 90
  (7.8 s so far). There are far too many preimages for a set of points. Intervals (the Rust
  and Ruby way) or counts (ours) are needed.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The valid cross-language table, measured sequentially after review: [`benchmarks.md`](benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input (185 instructions, 93 guarded, 73 mirrors),
`go test -bench . -benchmem -count 3`. The load average was ≈ 9–11 (other agents running), so
these numbers are **provisional**:

| Version | Time | Memory | Allocations |
|---|---|---|---|
| part one (one version) | 16 µs | 37 kB | 193 |
| **part two, optimised (spans with counts)** | **0.45–0.59 ms** | 574 kB | 400 |
| part two, naive brute force | refuses (window ≈ 3.7 · 10¹⁴) | | |
| *example:* part two naive (brute force, ±25,000) | 0.74 ms | 2.4 kB | 16 |
| *example:* part two optimised | 3.0–3.8 µs | 5.3 kB | 37 |

The *example* rows are the same benchmarks run without the real input, as in CI (e.g.
`AOC_DATA` pointing to a directory that holds only `examples/`).

Re-measured after the clean-up (`span.cut`, the shared `aoc.Add`/`aoc.Sub`; load 7–9, same
benchmarks, `-count 3`): part one 15–17 µs, part two 0.44–0.45 ms (before: 0.45–0.46 ms in the
same session), example naive 0.56 ms and optimised 2.3 µs. Allocations unchanged.

For comparison (their docs, also provisional): Rust part one 1.97 µs, part two 0.97 ms (backward
intervals with merging); Ruby + YJIT part one 103 µs, part two 11.3 ms (3.2 ms in the `_fast`
variant). Part two is already well under a millisecond, so it is not micro-optimised further
(the profile below shows where the rest would come from).

## Profiling

`make profile DAY=11` (all benchmarks together, so the naive brute force on the example is in it):

- **CPU:** the runtime (`kevent`, `madvise`, GC threads) takes about a third. Of our code,
  `program.run` (14 %) is almost all the naive brute force on the example. In the real-input
  benchmarks, parsing (`strings.Fields` 13 %, `parse` 19 % cumulative) is about as heavy as the
  part-two work itself (`overlay` 10 %, mostly sorting the events with `slices.SortFunc`).
- **Heap** (`-sample_index alloc_space`): `strings.Fields` and the `program` slice are 71 % of
  allocated bytes; `overlay`'s event slice, allocated once per instruction, is 24 %. A
  hand-written parser and a reused event buffer would remove most of the 400 allocations. Below
  a millisecond that is not worth the code.

## Tests

`go test ./day11 -v`:

- the example (both parts, both versions), and the example with `\r\n` and blank lines;
- the empty program (identity: 2026 and 1);
- small hand-made programs: a fold (`0 - acc if acc < 0`, two preimages), an overlap on a
  half-line, zero preimages (a valid answer), strict `<`/`>` at the boundary;
- malformed lines: a wrong operator, a missing number, a wrong guard, a number out of the `int`
  range, `math.MinInt` (reserved for −∞) and a guard at `MinInt + 1`;
- overflow: part one fails with `aoc.ErrOverflow`, and the brute force too (its window overflows),
  but part two still gives 1. The single preimage `2026 − 2X` lies outside `int`, but the
  puzzle's inputs are unbounded integers and the spans never have to name it;
- 300 random programs (`rand.NewPCG(2026, 11)`, 1–10 lines, constants and guards around ±2026)
  where the optimised versions must agree with the naive ones; the test checks that at least 100
  of them reach 2026;
- `TestPreimageCountsMatchATallyForEveryTarget`: 300 random programs with constants within ±20,
  where `countPreimages(t)` must equal a brute-force tally for *every* target t in −30..30. The
  first random test did not notice a deliberate off-by-one in a guard; this one does;
- the accepted answers on the real input (skipped without it).

Benchmarks: `BenchmarkPartOne` (the one version) and `BenchmarkPartTwo` (both versions) on the real
input, or on the example without it. The naive one refuses the real input (`errTooLarge` wraps
`aoc.ErrUnsupported`), so it abstains there: `Bench` skips its sub-benchmark and leaves it out of
the agreement check. On the example (CI) both run and must agree. The random test also asserts
that the brute force never refuses its programs, so that check always compares two versions.

**Integer range.** Plain `int` (64-bit) everywhere, every addition and subtraction checked. On our
input the largest `|acc|` in part one is 1.9 · 10¹³, the span ends reach 3.8 · 10¹³, and the counts
stay more than four orders of magnitude below 9.2 · 10¹⁸. (The Rust version
uses `i128` as a safety margin; `i64` would have been enough there too.)
