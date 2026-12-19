# Day 7: Lava Flows (Go)

Solution: [`day07/day07.go`](../day07/day07.go) · tests and benchmarks:
[`day07/day07_test.go`](../day07/day07_test.go) · other languages:
[Rust](../../rust/docs/day07.md), [Ruby](../../ruby/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line describes a named location (capital letters) in one of three ways: at fixed coordinates,
at an offset from another location, or exactly halfway between two others. Part one: the
coordinates `x,y` of `SHOVEL`. Part two: the coordinates of `X`.

The real input is less tidy than the statement suggests: many names are described two or three
times, many are never pinned down, and `X` appears only as an endpoint of one "halfway" line, so
it can only be found by solving backwards through several equations at once. Following the
instructions one by one (fill in whatever has a single unknown) finds `SHOVEL` but **not** `X` (we
tried this first, as a prototype, and it stopped with about a third of the names known).

Our input policy: every line is one more equation. Instructions that contradict each other
anywhere in the input are malformed (`aoc.ErrInput`), like unparsable lines. A target that is not
mentioned, not uniquely determined, or determined but not on integer coordinates has no answer
(`aoc.ErrNoAnswer`). A fraction beyond `int64` on the way is unsupported (`aoc.ErrOverflow`).

## The Go solution

Every line is a linear equation per axis, with the same coefficients for x and y: `Z between X
and Y` is 2Z − X − Y = 0, `Y is dx,dy from X` is Y − X = (dx, dy), `X is at x,y` is X = (x, y).
Repeated names on one line merge (`A between A and B` is A − B = 0). A name is determined
**exactly when, after elimination, its pivot row has no free names left** (this does not depend
on which names were chosen as pivots).

- **Reference** (`locate`): the lazy scheme of the Ruby port, the reference of the same-algorithm
  benchmark (`../../docs/algorithms.md`), with checked `int64` fractions. Names are interned to
  columns; a row is a short slice of (column, fraction) terms in insertion order (so the work never
  depends on map order) plus the right-hand side (x, y).
  - **Forward:** every new equation has all existing pivots substituted (`substitutePivots`). If
    nothing is left it must read 0 = 0 (otherwise: contradiction); else a name with coefficient
    ±1 becomes its pivot if there is one (dividing by ±1 keeps integers integers, `makePivot`) and
    the row is scaled to coefficient 1. Earlier rows are **not** touched.
  - **Lazy back-substitution:** only the target's row is brought up to date at the end. A row
    mentions only names that were free when it was added; those that became pivots later are
    substituted from their own rows, which are first brought up to date **in place** (an explicit
    stack, no recursion), so every row is updated at most once and the next reader finds it done.
    This is what makes the scheme linear on an adversarial chain (the Ruby port measured it;
    `TestLongChainStaysLinear` runs a 15,000-name chain here).
  - Fractions are pairs of `int` reduced by gcd, with cross-cancelling before multiplying; every
    product and difference goes through `aoc.Mul`/`aoc.Sub`, and an overflow (or the coordinate
    `math.MinInt`, which has no positive counterpart) is `aoc.ErrOverflow`.
- **Naive** (`naive`): textbook Gauss–Jordan with `math/big` rationals, rows as
  `map[string]*big.Rat`; every new equation scans all pivot rows twice (to reduce it, and to
  eliminate its pivot from them). Exact, so it stays as the test oracle: on inputs whose fractions
  leave `int64` it answers where the reference reports the overflow (`TestHugeIntermediateValues`).

**What changed for the shared reference (2026-12-19).** Go's optimised version was an incremental
Gauss–Jordan: a new pivot was eliminated at once from every earlier row that held it, found through
per-column occurrence lists, and an overflow fell back to the `math/big` version. The lazy scheme
replaces the occurrence lists (no eager elimination at all), and the fallback is gone: no port uses
big numbers in the timed code, so an overflow is now `ErrUnsupported`, never a silent wrong value
(the real input never overflows).

**A deliberate difference from Rust.** Because the equations are solved over the rationals, a
"between" whose midpoint is not a grid point still holds as an equation. If another line pins
that location to integer coordinates, the input contradicts itself and is rejected as malformed
(`aoc.ErrInput`). Rust instead treats such a midpoint as unknown and goes on. Example: SHOVEL is
between A (0,0) and B (1,0) and also at 7,7. Rust answers 7,7; Go rejects the input. The
statement defines "between" as *exactly halfway*, so we read the input as contradictory. Real
inputs never hit this (both answers agree), and `TestContradictionsAreMalformed` covers it.

## Best variant

Best = reference: there is no `best.go` for this day, and the "best per language" benchmark
uses `PartOne`/`PartTwo`. On 2026-12-19 we timed the old optimised version (eager Gauss–Jordan with
per-column occurrence lists and the `math/big` fallback) against the lazy reference (`-count 3`,
real input, load average ≈ 4, so **provisional**). The old version was **slower** in both parts:
383–397 µs, 472 kB and 3,897 allocations per call, against 222–236 µs, 373 kB and 3,221 for the
reference. Lazy back-substitution touches fewer rows than eager elimination, so the rewrite was
also the faster Go solution. The fallback only matters for inputs whose fractions leave `int64`,
and the real input has none. In those cases the reference reports `aoc.ErrOverflow` and the naive
`math/big` version gives the exact answer.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench . -benchmem`:

| Version | Part one | Part two | Memory | Allocations |
|---|---|---|---|---|
| naive: `big.Rat` rows keyed by name | 10.9 ms | 10.9 ms | 3.4 MB | 128,000 |
| incremental Gauss–Jordan, occurrence lists, `math/big` fallback (until 2026-12-19) | 405–425 µs | 405–425 µs | 472 kB | 3,897 |
| **reference: lazy back-substitution, ±1 pivots** | **235–238 µs** | **237–256 µs** | 403 kB | 4,164 |

The last two rows were measured together, old and new test binaries run alternately on 2026-12-19 (`-bench /optimised -count 3`, two rounds), load average 14 falling to 4 while other agents worked, so **provisional**: the incremental version took 366–396 µs in the same runs, so the lazy scheme is about a third faster on our input as well, besides being linear on the adversarial chain. A row is updated at most once, and no earlier row is touched when a pivot is added.

Both parts solve the same full system (the consistency check is global), so they cost the same.
Earlier steps of the incremental version, measured under load: the parse error built only on
failure (a third of all allocations had been a `fmt.Errorf` per line, just in case), terms in a
`[3]term` array, then `aoc.Mul`/`Sub` instead of hand-written checks. Rejected then: the same
structure with `*big.Rat` entries, 5.7× slower because `math/big` allocates on almost every
operation.

## Profiling

`make profile DAY=07` (before the shared reference):

- **CPU:** half of the samples are the runtime (`kevent`, `madvise`: garbage collection, mostly
  of the naive version's `big.Rat`s). Of the code: string-keyed map access
  (`mapaccess2_faststr`, `memHashAES`: the naive rows and the name interning), map iteration
  (the naive scans of all pivots), `gcd`.
- **Heap** (`alloc_space`): the largest allocators are `math/big` (`nat.make`, naive), the
  optimised rows and `strings.Fields` in the parser.

## Tests

`go test ./day07 -v`: both examples (the first has no `X`: `ErrNoAnswer`; in the second `X` is
found backwards through a halfway line), a two-name cycle that needs elimination (and gives
thirds: no integer answer), consistent duplicates, self-references (`SHOVEL between SHOVEL and
A`, `between A and A`, a zero offset from itself), sign forms; contradictions (also one far from
the target) are `ErrInput`; missing, free and half-integer targets and empty input are
`ErrNoAnswer`; `\r\n` and blank lines; twelve malformed lines (one a coordinate beyond int64);
values beyond int64 (a doubling chain to 2⁷⁰ and a halving chain to 2⁻⁷⁰: the naive version
answers, the reference reports the overflow) and coordinates at both ends of the int64 range; a
15,000-name chain resolved only at the end (linear, no recursion); 300 random instruction sets
(mostly true, sometimes a lie, so all three outcomes occur) where the reference must agree with
the naive version (`rand.NewPCG(2026, 7)`), and the accepted answers on the real input (skipped
without it).

Integer range: any coordinate that fits in an `int` (64-bit) is accepted; larger ones are
malformed input. Intermediate fractions are checked `int64` pairs; an overflow, or a coordinate of
`math.MinInt` that has to be negated, is `aoc.ErrUnsupported`.
