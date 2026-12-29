# Day 7: Lava Flows (Ruby)

Solution: [`lib/advent_of_code/day07.rb`](../lib/advent_of_code/day07.rb) · tests:
[`test/day07_test.rb`](../test/day07_test.rb) · benchmark: [`bench/day07.rb`](../bench/day07.rb) · other
languages: [Rust](../../rust/docs/day07.md), [Go](../../go/docs/day07.md),
[Swift](../../swift/docs/day07.md), [Kotlin](../../kotlin/docs/day07.md),
[Python](../../python/docs/day07.md), [Elixir](../../elixir/docs/day07.md),
[Elm](../../elm/docs/day07.md), [Rattle](../../rattle/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each input line places a named location in the plane in one of three ways: by fixed
coordinates, by an offset `(dx, dy)` from another location, or exactly halfway between two
other locations. Part 1: where is `SHOVEL`? Part 2: where is `X`? The answer is the text `x,y`.

What the input shows (matches the notes on the Rust version):

- Names are **not unique**, although the puzzle says they are: some locations are described two
  or three times (always consistently).
- Descriptions can form cycles (`P` is between `Q` and `C`, `Q` is between `P` and `T`).
- `X` has no line of its own; it only appears as a neighbour ("`W` is between `C` and `X`"), so
  going "from the known to the unknown" never finds it. Only subtracting the two descriptions of
  `W` gives `X = T`. `data/examples/07-2.txt` is our own example of exactly that (part 2 has no
  example in the puzzle).

Contract: each line must match one of three anchored patterns, anything else raises
`ArgumentError`. A location that is undetermined, or lies between grid points, gives `nil`; so
does a contradiction (an equation reducing to `0 = non-zero`) **anywhere** in the input. Ruby
computes exactly with `Rational`: where the other ports' checked 64-bit fractions refuse a
number, Ruby gives the exact location (user decision, 2026-12-19).

## Algorithm

Each line is a linear equation over positions as `Complex` numbers (`x + y·i`, so both
coordinates are solved together): `N = p`, `N − B = d`, `2N − A − B = 0`. The shared reference
([`../../docs/algorithms.md`](../../docs/algorithms.md)) is this port's elimination:

- **Forward elimination without back substitution:** a new equation gets rid of the pivots in it
  and becomes the row of a new pivot; older rows do not change.
- **Lazy back substitution with "path compression":** a pivot row is brought up to date in place
  before it is substituted, so one pass suffices and the next reader finds it done. Only the row
  we read is substituted at the end. An explicit stack (not recursion) handles chains of
  thousands of stale rows; it cannot loop, since a row only ever mentions newer pivots.
- **Pivots with coefficient ±1** keep integers integers; only the halving of a midpoint makes a
  `Rational`.

Whether a location is determined, and its value, are properties of the system, not of the
pivot order, so any correct elimination must agree. Complexity: O(n³) in the worst case like any
Gaussian elimination, but almost linear on the sparse input (rows keep 1–10 terms). Memory O(n).

## Best variant

None: the reference is the best. The shared reference kept this port's solver; re-measured
2026-12-19 (our own warm loop, alternating in one process, load average ≈ 4), the code it
replaced is no faster (both parts 1.8–1.95 ms in either version).

## Naive version

`part_*_naive` is textbook Gauss–Jordan: every new pivot (the first name of the row) is
eliminated from all earlier rows straight away, so it touches every row on every equation.

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | 49.34 ms | 4.58 ms | – |
| 2 | 48.98 ms | 4.54 ms | – |

The reference is 11× faster than the naive version in both parts (the ~17× below was the 2026-12-09
code).

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, YJIT, benchmark-ips, real input, 2026-12-09, load average ≈ 4, so preliminary;
both parts cost the same.

| Version | part 1 | part 2 | |
|---|---|---|---|
| naive: Gauss–Jordan over everything | 24.6 ms | 25.2 ms | |
| final (2026-12-09) | 1.47 ms | 1.48 ms | ~17× faster |

Elimination variants, part 2 including parsing, a single run:

| Elimination variant | Time |
|---|---|
| naive Gauss–Jordan | 25.97 ms |
| forward + repeated passes, first name as pivot | 2.39 ms |
| forward + repeated passes, pivot ±1 | 1.60 ms |
| forward + lazy update, first name as pivot | 2.45 ms |
| **forward + lazy update, pivot ±1 (final)** | **1.54 ms** |

- **Skipping back substitution into all rows** gives ~10×.
- **Pivot ±1** another ~1.5×: with the first name as pivot every midpoint row is halved and
  everything after it is fractions, heap objects that allocate on every operation.
- **Lazy update instead of repeated passes:** ~4 % on the real input, but linear instead of
  quadratic on a reversed chain (1,000 offsets + 2,000 midpoints on its end: 0.74 s with passes
  vs. 0.010 s).
- **Symbols instead of strings** as names: ~5 % in parsing.

Revision of 2026-12-12 (strict regex parsing and the explicit stack, both for robustness;
measured in one process against the old code, load average 8–14, provisional): parsing 721 →
822 µs (+14 %), `part_one` 1.55 → 1.92 ms, `part_two` 1.51 → 1.89 ms. On the worst-case shape the
stack is 1.65× slower than the recursion at 1,000 links, but still linear, and it solves a
reversed chain of 100,000 links (0.35 s CRuby, 0.57 s Spinel, whole process) where the recursion
hit `SystemStackError` at ~3,500. `each_key.find` (an `Enumerator` per step) made the stack 1.45×
slower than the recursion; `keys.find` brought it to ~1.2×.

Rejected:
- **Propagation "from the known"** (a queue of equations with one unknown): 1.37× faster for
  part 1, but handles neither cycles nor part 2 and misses contradictions elsewhere; as a
  pre-step for part 2 it gained nothing.
- **Gauss–Jordan with an index of rows per name:** 3.13 vs. 1.49 ms, and quadratic on a reversed
  chain (10,000 links: 16 s).
- **Sorting equations by number of terms:** 6 %, not worth it.
- **A fixed pivot order** (smallest name): a simpler back substitution, but gives up the ±1 pivot
  and the in-place update.
- **The word-splitting parser:** ~0.1 ms faster than the regexes, but it read `A is between B`
  as `A = B` and crashed on `A is foo`.
- **Union-find with offsets** (the final Rust version): not tried; a second data structure with
  its own contradiction logic, for the ~45 % of the time that elimination takes.

## Tests

`test/day07_test.rb`, the reference and the naive solver: the puzzle example and our own, `X`
found only through a neighbour, repeated descriptions, solvable and unsolvable cycles,
contradictions, half coordinates (no answer themselves, but exact on the way), numbers beyond 64
bits, parser edge cases and malformed lines, a reversed chain of 10,000 links (reference only;
the naive solver is quadratic there) and 300 random inputs where every name must agree between
the two solvers.

## Spinel

Compiles and gives CRuby's answers (2026-12-09, again after the 2026-12-12 revision, including the
chain of 100,000 links; again on the current code in the 2026-12-19 run of
[`../../docs/benchmarks.md`](../../docs/benchmarks.md), which checks the answers). `Complex`,
`Rational` and dynamic symbols work. On real inputs the numbers stay small; only long chains of huge
offsets would exceed 2⁶³, where Spinel raises and CRuby goes on with Bignums.

## Inconsistencies

- The puzzle claims that names are unique; the input does not satisfy that (see Task).
- Rust's best part 1 treats a midpoint with half coordinates as "unknown"; Rust's reference and the
  whole Ruby solution compute exact fractions. On the real input this does not change the
  result.
