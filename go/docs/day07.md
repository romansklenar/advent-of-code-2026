# Day 7: Lava Flows (Go)

Solution: [`day07/day07.go`](../day07/day07.go) · tests and benchmarks:
[`day07/day07_test.go`](../day07/day07_test.go) · other languages:
[Rust](../../rust/docs/day07.md), [Ruby](../../ruby/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line describes a named location (capital letters) in one of three ways: at fixed coordinates,
at an offset from another location, or exactly halfway between two others. Part one: the
coordinates `x,y` of `SHOVEL`. Part two: the coordinates of `X`.

The real input is less tidy than the statement suggests: 192 names are described two or three
times, many names are never pinned down, and `X` appears only as an endpoint of one "halfway"
line, so it can only be found by solving backwards through several equations at once. Following
the instructions one by one (fill in whatever has a single unknown) finds `SHOVEL` but **not** `X`
(we tried this first, as a prototype, and it stopped with 294 of 891 names known).

Our input policy: every line is one more equation. Instructions that contradict each other
anywhere in the input are malformed (`aoc.ErrInput`), like unparsable lines. A target that is not
mentioned, not uniquely determined, or determined but not on integer coordinates has no answer
(`aoc.ErrNoAnswer`).

## The Go solution

Every line is a linear equation per axis, with the same coefficients for x and y: `Z between X
and Y` is 2Z − X − Y = 0, `Y is dx,dy from X` is Y − X = (dx, dy), `X is at x,y` is X = (x, y).
Repeated names on one line merge (`A between A and B` is A − B = 0). Both versions run
**Gauss–Jordan elimination** with exact fractions and two right-hand sides (x and y): each
equation is reduced by the pivot rows found so far; if nothing is left it must read 0 = 0
(otherwise: contradiction), else one of its names becomes a pivot and is eliminated from every
other pivot row. In the end each pivot row reads pivot + Σ c·free = rhs, so a name is determined
**exactly when it is a pivot whose row has no free names left** (this does not depend on which
names were chosen as pivots).

- **Naive** (`naive`): rows are `map[string]*big.Rat`, and every new equation scans all pivot
  rows twice (to reduce it, and to eliminate its pivot from them). O(E·P) map operations on top
  of the elimination itself, for E equations and P pivots; `math/big` allocates on every step.
- **Optimised** (`locate`, `eliminate`): names interned to column indices in one pass up front;
  rows are short slices of (column, fraction); a new equation is reduced only by the pivots of its
  own (≤ 3) names, since pivot rows never contain another pivot column; each column keeps the
  list of pivot rows it may occur in, so a new pivot is eliminated only from those. Fractions are
  pairs of `int` reduced by gcd, with cross-cancelling before multiplying; every product and
  difference goes through the overflow-checked `aoc.Mul`/`aoc.Sub`, and each operation returns
  whether it fit (no shared flag). On overflow (or a numerator of `math.MinInt`, which has no
  positive counterpart) `eliminate` returns the package-internal `errFracOverflow` and `locate`
  falls back to the `math/big` version, so the answer is exact in every case. After the
  elimination every row on the real input has 1–3 entries (measured once with a temporary
  counter).

**A deliberate difference from Rust.** Because the equations are solved over the rationals, a
"between" whose midpoint is not a grid point still holds as an equation. If another line pins
that location to integer coordinates, the input contradicts itself and is rejected as malformed
(`aoc.ErrInput`). Rust instead treats such a midpoint as unknown and goes on. Example: SHOVEL is
between A (0,0) and B (1,0) and also at 7,7. Rust answers 7,7; Go rejects the input. The
statement defines "between" as *exactly halfway*, so we read the input as contradictory. Real
inputs never hit this (both answers agree), and `TestContradictionsAreMalformed` covers it.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input (790 lines, 891 names), `go test -bench . -benchmem`, load
average ≈ 12–17 (several agents running in parallel), so **provisional**:

| Version | Part one | Part two | Memory | Allocations |
|---|---|---|---|---|
| naive: `big.Rat` rows keyed by name | 10.9 ms | 10.9 ms | 3.4 MB | 128,000 |
| first optimised: indices, int64 fractions, occurrence lists | 650 µs | 690 µs | 728 kB | 8,525 |
| + the parse error built only on failure | 423 µs | 425 µs | 574 kB | 4,574 |
| + terms in a `[3]term` array | 417 µs | 421 µs | 636 kB | 2,769 |
| **simplified (final):** `aoc.Mul`/`Sub`, columns up front, no coordinate cap | **405–425 µs** | **405–425 µs** | 472 kB | 3,897 |
| rejected: the optimised structure with `*big.Rat` entries | 2.17 ms | 2.17 ms | 2.99 MB | 120,990 |

Both parts solve the same full system (the consistency check is global), so they cost the same.
For comparison (their docs): Rust 53 µs / 104 µs (part one resolves step by step, part two
eliminates), Ruby + YJIT 1.47 ms / 1.48 ms.

The simplification pass (load average ≈ 6–8, old and new run alternately: 365–395 µs before,
390–440 µs after, so ≈ 5 % slower) replaced the hand-written `mulCheck`/`addCheck` (on
`math/bits.Mul64`), the shared `*ok` flag and the 10¹² coordinate cap with `aoc.Mul`/`aoc.Sub` and
per-operation results; the overflow fallback alone keeps every answer exact. Columns are now
assigned in one pass and `pivotRow`/`occurs` are sized up front, which saves memory (636 →
472 kB); the extra allocations are the small `added` slices that `sparseRow.sub` returns so that
the caller records the new occurrences. The naive version now finds
its pivot with `slices.Min(slices.Collect(maps.Keys(...)))`: 10.8–10.9 ms, 3.36 MB, 129,600
allocations (it was 10.9 ms, 3.4 MB, 128,000).

**Rejected: `*big.Rat` in the optimised version.** Keeping the interned columns, sparse rows and
occurrence lists but storing `*big.Rat` coefficients would remove the int fractions and the
fallback altogether. It ran at 2.16–2.20 ms (alternating with the int version at 365–395 µs, load
≈ 9–11): 5.7× slower and over a millisecond, because `math/big` allocates on almost every
operation (120,990 allocations, close to the naive 128,000). We would have taken the simpler code
within about 2× of the int version; at 5.7× the int fractions stay.

The third row is a lesson from the profile: `parseLine` built its "not an instruction" error
(`fmt.Errorf` + `%q`) for **every** line, just in case, which was a third of all allocations.

## Profiling

`make profile DAY=07`:

- **CPU:** half of the samples are the runtime (`kevent`, `madvise`: garbage collection, mostly
  of the naive version's `big.Rat`s). Of the code: string-keyed map access
  (`mapaccess2_faststr`, `memHashAES`: the naive rows and the name interning), map iteration
  (the naive scans of all pivots), `gcd`.
- **Heap** (`alloc_space`): before the fix above, `aoc.Inputf`/`fmt.Errorf` were 16 % of all
  bytes; now the largest allocators are `math/big` (`nat.make`, naive), the optimised rows
  (`eliminate`) and `strings.Fields` in the parser.

## Tests

`go test ./day07 -v`: both examples (the first has no `X`: `ErrNoAnswer`; in the second `X` is
found backwards through a halfway line), a two-name cycle that needs elimination (and gives
thirds: no integer answer), consistent duplicates, self-references (`SHOVEL between SHOVEL and
A`, `between A and A`, a zero offset from itself), sign forms; contradictions (also one far from
the target) are `ErrInput`; missing, free and half-integer targets and empty input are
`ErrNoAnswer`; `\r\n` and blank lines; twelve malformed lines (one a coordinate beyond int64);
values beyond int64 (a doubling chain to 2⁷⁰ and a halving chain to 2⁻⁷⁰, where the test also
checks that the int elimination really overflows and the fallback answers) and coordinates at
both ends of the int64 range; 300 random instruction sets (mostly true, sometimes
a lie, so all three outcomes occur) where the optimised versions must agree with the naive ones
(`rand.NewPCG(2026, 7)`), and the accepted answers on the real input (skipped without it).

Integer range: any coordinate that fits in an `int` (64-bit) is accepted; larger ones are
malformed input. Intermediate fractions are exact in any case: `int` with overflow checks
(`aoc.Mul`/`aoc.Sub`), `math/big` after an overflow; the answer is printed from whichever
succeeded.
