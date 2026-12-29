# Day 11: Sprawling Warehouse (Go)

Solution: [`day11/day11.go`](../day11/day11.go) · tests and benchmarks:
[`day11/day11_test.go`](../day11/day11_test.go) · other languages: [Rust](../../rust/docs/day11.md),
[Swift](../../swift/docs/day11.md), [Kotlin](../../kotlin/docs/day11.md),
[Python](../../python/docs/day11.md), [Elixir](../../elixir/docs/day11.md),
[Elm](../../elm/docs/day11.md), [Ruby](../../ruby/docs/day11.md),
[Rattle](../../rattle/docs/day11.md)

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
  far too wide on our input, so the naive version refuses windows wider than 2 × 10⁷
  (`bound` above 10⁷; `errTooLarge`, wrapping `aoc.ErrUnsupported`). It is the reference on the
  example and on small random programs.
- **Optimised** (`PartTwo`, `countPreimages`): instead of following inputs, follow *how many inputs
  reach each `acc` value*. That count is a step function of `acc`, kept as an **unsorted list of
  deltas** `{at, count}`: from `at` upwards, `count` more inputs reach each value, so the count at
  `v` is the sum of the deltas at `≤ v`. Only inputs in the window `|x| ≤ bound = 2026 + Σ|X|` can
  reach 2026, so the list starts as `+1` at `−bound` and `−1` at `bound + 1`; its counts always sum
  to 0, which is what lets a mirror image work on it. For each instruction:
  - every delta on the side of the guard where the line runs is moved: a shift `+X` moves it to
    `at + X`, the mirror image `X − acc` turns the step between `at − 1` and `at` into the opposite
    step between `X − at` and `X − at + 1`, i.e. `{X − at + 1, −count}`;
  - a guard cuts the step function at its boundary `cut` (`y` for `<`, `y + 1` for `>`): with `K`
    the count just below `cut` (the sum of the deltas below it, taken before moving), the lower side
    gets `{cut, −K}` and the upper side `{cut, +K}`, and the one on the running side is moved with
    it. Nothing is sorted or merged.

  The answer is the sum of the deltas at `≤ 2026`. A guard adds at most two deltas (none when
  `K = 0`), so the list grows linearly: on our input about one delta per instruction throughout, with far
  fewer distinct positions. No compaction is needed. That gives O(n · m) for m deltas (at most
  two per guard), about 40 µs after parsing. Every position, `K` and the final sum are
  overflow-checked (`aoc.Add`/`aoc.Sub`, failing with `aoc.ErrOverflow`); `−K` cannot overflow,
  as `K` counts inputs (0 ≤ K ≤ 2 · bound + 1). Idea seen in community solutions, see
  [community.md](community.md); the design and code here are our own.

  *Before* (until this change): a sorted list of `span{lo, hi, count}` from −∞ to +∞
  (`math.MinInt`/`MaxInt` as sentinels), each span cut at the guard and moved, then an `overlay`
  that sorted the span ends of both halves and merged equal neighbours. Same idea, but the sort and the sentinels cost 60 more lines and 8× the time (see
  Measurements). The window replaces the sentinels; its price is that an input whose window
  `bound` overflows `int` now fails with `aoc.ErrOverflow` (see Tests).

  The original Rust and Ruby solutions went *backwards* from {2026}: the preimage of a set of
  intervals is again a set of intervals, and they summed the lengths at the end. That set ends up
  with very many intervals. Going forwards with counts never has to list the preimages, only how
  many land on each value, so the list stays far shorter. Since the shared reference
  ([`../../docs/algorithms.md`](../../docs/algorithms.md)) every port uses these forward deltas;
  Rust keeps the backward intervals as its naive twin.

### Rejected attempts

Both were measured on the real input with a throwaway test before the span version existed:

- **Forward pieces of inputs.** Split the integer line into intervals of `x` on which the program
  so far is `acc = ±x + c`, and split again at every guard. Each final piece holds at most one
  preimage, so there are at least as many pieces as preimages, far too many to list. Measured: the
  number grew exponentially, past a million well before the end, even with neighbours merged. Stopped
  there.
- **Backward sets of points.** Start from {2026} and undo each instruction (≤ 2 preimages per
  value). Over ten million points
  before the start was reached (7.8 s so far). There are far too many preimages for a set of points. Intervals (the original
  Rust and Ruby way) or counts (ours) are needed.

## Best variant

The code is unchanged since before the shared reference: the reference algorithm was already
Go's own, so **best = reference** (`PartOne`/`PartTwo`; no `best.go`). The "best per language"
benchmark uses the `simulation` (part one) and `optimised` (part two) sub-benchmarks.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input,
`go test -bench . -benchmem -count 3`. The load average was ≈ 9–11 (other agents running), so
these numbers are **provisional**:

| Version | Time | Memory | Allocations |
|---|---|---|---|
| part one (one version) | 16 µs | 37 kB | 193 |
| **part two, optimised: unsorted deltas** (load 6.7–7.5, see below) | **53.8–54.3 µs** | 45 kB | 200 |
| part two, optimised: sorted spans (before the deltas) | 0.45–0.59 ms | 574 kB | 400 |
| part two, naive brute force | refuses (window ≈ 3.7 · 10¹⁴) | | |
| *example:* part two naive (brute force, ±25,000) | 0.74 ms | 2.4 kB | 16 |
| *example:* part two optimised (spans) | 3.0–3.8 µs | 5.3 kB | 37 |
| *example:* part two optimised (deltas, load 6.1–7.0) | 1.12–1.14 µs | 2.9 kB | 19 |

The *example* rows are the same benchmarks run without the real input, as in CI (e.g.
`AOC_DATA` pointing to a directory that holds only `examples/`).

Re-measured after the clean-up (`span.cut`, the shared `aoc.Add`/`aoc.Sub`; load 7–9, same
benchmarks, `-count 3`): part one 15–17 µs, part two 0.44–0.45 ms (before: 0.45–0.46 ms in the
same session), example naive 0.56 ms and optimised 2.3 µs. Allocations unchanged.

**Unsorted deltas vs sorted spans** (the community idea, see above). Old and new
`countPreimages` (each with parsing) in one test binary, 1 s runs alternated old/new five times,
load 5.4–7.1 before and after: spans 440–447 µs, 574 kB, 400 allocations; deltas **53–57 µs**,
45 kB, 200 allocations, about 8× faster. The official benchmark afterwards (`-count 3`, load
6.7–7.5): part one 14.2–14.5 µs, part two **53.8–54.3 µs**; parsing (≈ 14 µs, the part one
number) is now a quarter of part two. Lines in `day11.go`: 319 → 259.

For comparison, before the shared reference (their docs at the time, also provisional): Rust
part one 1.97 µs, part two 0.97 ms (backward intervals with merging); Ruby + YJIT part one 103 µs,
part two 11.3 ms (3.2 ms in the `_fast` variant). Rust's reference now uses the forward deltas
too; the current numbers of every language are in [`../../docs/benchmarks.md`](../../docs/benchmarks.md). Part two is well under a millisecond, so it is not micro-optimised further.

## Profiling

`make profile DAY=11` (all benchmarks together, so the naive brute force on the example is in it),
taken with the span version; with the deltas, `overlay` and its sort are gone, so parsing is the
larger share of part two:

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
  range, and the two values at each end of it (`math.MinInt`, a guard at `MinInt + 1`), which the
  parser refuses so that a `>` guard's `y + 1` and every `|X|` in `bound` fit;
- overflow: part one fails with `aoc.ErrOverflow`, and so does part two, both versions: the window
  `bound` that must hold every preimage overflows. (The span version with ±∞ sentinels answered 1
  here, the single preimage `2026 − 2X`, which lies outside `int`; the finite window gives that
  up, and fails loudly instead of answering wrongly);
- 300 random programs (`rand.NewPCG(2026, 11)`, 1–10 lines, constants and guards around ±2026)
  where the optimised versions must agree with the naive ones; the test checks that at least 100
  of them reach 2026;
- `TestPreimageCountsMatchATallyForEveryTarget`: 300 random programs with constants within ±20,
  where `countPreimages(t)` must equal a brute-force tally for *every* target t in −30..30. The
  first random test did not notice a deliberate off-by-one in a guard; this one does. With the
  deltas, dropping the `+ 1` of the mirror image or the `+ 1` of a `>` guard's cut each turns it
  (and the example and accepted answers) red;
- the accepted answers on the real input (skipped without it).

Benchmarks: `BenchmarkPartOne` (the one version) and `BenchmarkPartTwo` (both versions) on the real
input, or on the example without it. The naive one refuses the real input (`errTooLarge` wraps
`aoc.ErrUnsupported`), so it abstains there: `Bench` skips its sub-benchmark and leaves it out of
the agreement check. On the example (CI) both run and must agree. The random test also asserts
that the brute force never refuses its programs, so that check always compares two versions.

**Integer range.** Plain `int` (64-bit) everywhere, every addition and subtraction checked. On our
input every value and count stays far below the limit. (Rust's reference
also uses checked `i64`; only its `best` part one computes in `i128`.)
