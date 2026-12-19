# Day 7: Lava Flows

Solution: [`src/bin/07.rs`](../src/bin/07.rs) · benchmark: [`benches/day07.rs`](../benches/day07.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

> **Reference algorithm (2026-12-19).** Both parts now use the algorithm every port shares
> ([`../../docs/algorithms.md`](../../docs/algorithms.md)): the Ruby port's forward elimination
> with ±1 pivots and lazy back substitution, one solver for both parts, in checked `i64`
> fractions. The earlier Rust-only versions (forward propagation for part one, union-find plus
> sparse elimination for part two, `num-rational`, `FxHashMap`) live on as the best variant
> (`pub mod best`); see "Best variant" and "History".

## Task

Every line places a named point of the plane: at fixed coordinates (`Z is at x,y`), at an offset
from another point (`Z is dx,dy from A`), or exactly halfway between two others
(`Z is between A and B`).

- **Part 1:** the coordinates of `SHOVEL` (the puzzle's example gives `10185,13797`).
- **Part 2:** the coordinates of `X`, which never has a line of its own: it only appears as
  somebody else's neighbour. The puzzle has no example for part two; `data/examples/07-2.txt` is
  our own (`X` = `10,7`).

Findings that shaped the solution: names repeat (several lines describe the same point by
different routes), many names are referenced but never placed, and lines can form cycles. Part two
cannot be found by following lines forwards: two lines "`W` between `C` and `X`" and "`W` between
`C` and `T`" give `X = T` only when the equations are combined.

## Input contract (shared with the Go and Rattle ports)

Words are separated by any whitespace; blank lines are skipped. A line is exactly one of the three
forms above; names are capital letters only; coordinates and offsets are `i64` integers with an
optional `+` or `-`. Anything else is malformed. The answer is `None` when the input is malformed,
any two lines contradict each other (anywhere, even far from the wanted point), the wanted name is
missing or not determined, its coordinates are not whole numbers, or a number overflows `i64`.

Changes against the previous Rust contract: names used to be any text and are now capital letters;
part one used to propagate forwards, where a midpoint between grid points was "unknown" and a line
referring to itself with a non-zero offset was ignored. In the shared solver both are equations,
so they now make the input contradictory (`None`). A coordinate of `i64::MIN` can overflow when
it is negated during substitution, which also gives `None` (the Go port falls back to big
integers there).

## Algorithm

Each line is a linear equation over the locations, with one set of coefficients for both
coordinates and a right-hand side `[x, y]`:

| Line | Equation |
|---|---|
| `Z is at p` | `Z = p` |
| `Z is d from A` | `Z − A = d` |
| `Z is between A and B` | `2Z − A − B = 0` |

Locations are numbered in order of appearance; a row is a `Vec<(location, Frac)>` sorted by
location (a repeated name is merged, `A is between A and B` is `A − B = 0`).

**Forward elimination (`eliminate`).** Each new equation first gets every pivot it mentions
replaced by that pivot's row (`substitute_pivots`). If nothing is left, the right-hand side must be
zero (otherwise a contradiction). Else a name with coefficient ±1 becomes the new pivot (dividing by
it keeps integers integers; otherwise the first name), and the row is stored with coefficient 1
there. A stored row mentions none of the pivots that existed when it was added.

**Lazy back substitution (`substitute_pivots`).** A pivot row can go stale: it may mention pivots
added after it. Before such a row is used it is brought up to date in place, recursively (with an
explicit stack, since a chain of stale rows can be long), so every row is updated at most once per
staleness and the next reader finds it done. Rows only mention newer pivots, so this cannot loop.
This is what makes the scheme linear on the adversarial chain in `ruby/docs/day07.md`, where
Gauss–Jordan variants that touch every row per pivot are quadratic.

**Reading the answer (`locate`).** The wanted name must be a pivot; its row is brought up to date
and must then contain only the pivot. The right-hand side is the point, an answer only if both
coordinates are whole numbers.

**Fractions (`Frac`).** A hand-written `num / den` pair of `i64` in lowest terms with `den > 0`,
about 60 lines: `new`, `sub`, `mul` (cancelling crosswise first) and `div`, each checked, so an
overflow or a division by zero is `None`, never a panic or a wrapped value.

**Naive twins** (`part_one_naive`, `part_two_naive`, via `locate_naive`): the same parser and
fractions, textbook Gauss–Jordan elimination: each new row is reduced by every pivot, its first
name becomes the pivot, and that pivot is eliminated from all earlier rows at once.

## Best variant (`best::part_one_best`, `best::part_two_best`)

For the "best per language" benchmark the earlier optimised version lives on in `pub mod best`
below the reference code in `src/bin/07.rs`, restored from commit `90e72ff` (`git show
90e72ff:rust/src/bin/07.rs`, its notes in `git show 90e72ff:rust/docs/day07.md`):

- a byte parser by words (`Rules::parse`) that interns every name once, names of up to 8 bytes
  packed into a `u64` key of an `FxHashMap`, so the solvers index plain `Vec`s;
- **part one:** dependency-driven forward propagation (`resolve`): each rule counts its unknown
  inputs and is evaluated exactly once, when the last one becomes known, which is also the
  conflict check;
- **part two:** a weighted union-find (`Groups`) for `at` and `from` lines, which only fix
  integer differences, then sparse forward elimination (`Eliminator`) of the `between` lines
  over group roots in `num_rational::Ratio<i64>`, with one back substitution at the end.

Where it differs from the reference:

- part one answers by propagation, not by the linear system: a midpoint between grid points is
  "unknown" rather than an equation, a line referring to itself is ignored, a name that can only
  be found backwards stays unknown, and a contradiction counts only once both sides are known.
  So it gives the same answer wherever both give one, but answers or rejects some inputs the
  reference treats differently;
- names are any words without spaces (the reference: capital letters only); numbers have at most
  18 digits;
- part two solves the same system as the reference (contradictions anywhere are `None`), with
  `num-rational` and `FxHashMap`, both outside the reference's rules;
- the old naive twins and the intermediate steps (`resolve_all`, `resolve_passes`,
  `solve_linear_naive`, `solve_linear_ids`) were not restored: today's naive twins are the
  oracle.

Its tests (`best::tests`) cover both examples, propagation (repeated names, cycles, conflicts,
an odd midpoint), parser edge cases, overflow, backwards and elimination cases for part two, and
generated inputs: part two must equal the naive twin on 3000 random systems, part one must equal
it on 2000 random inputs wherever both answer.

## Tests

`cargo test --bin 07`: both examples (also intermediate locations, a determined half-integer point
that is no answer, a name that stays undetermined), determined locations (duplicates, a name in
its own midpoint, `+0,-0` from itself, backwards through offsets and midpoints, a case that needs
elimination, a consistent but undetermined cycle, coordinates up to ±`i64::MAX`), no answer
(empty input, free names, a half-integer answer, contradictions anywhere, a contradiction found
only by elimination, an odd midpoint against a direct location), the parser (CRLF, tabs, extra
spaces, `+`, long names; twelve malformed lines including lowercase names, digits in names and an
out-of-range number), overflow (a chain of offsets beyond `i64`, doubling and halving 70 times),
a chain of 5000 stale rows, the fraction type, and 1000 random systems where the reference and the
naive twin must agree for every name (both outcomes, found and `None`, occur often).

## Benchmark

`cargo bench --bench day07` checks naive == reference == best, then times `part_one_naive`,
`part_one` and `best::part_one_best` on the input, and the three part-two functions on the input (the example `07-2.txt`
in CI, the only one with an `X`).

Before the change (`--quick`, 2026-12-19, load average about 6.6, real input): `part_one`
34.5 µs, `part_two` 147 µs, `part_one_naive` 321 µs, `part_two_naive` 3.15 ms. After it (`--quick`,
measured one day after another while other agents were busy, load average 13–46, so only the
ratios within a row are reliable):

| Function | before (Rust-only algorithm) | after (reference) |
|---|---|---|
| `part_one` | 34.5 µs | 243 µs |
| `part_two` | 147 µs | 241 µs |
| `part_one_naive` / `part_two_naive` | 321 µs / 3.15 ms | 1.77 / 1.73 ms |

Part one is now the same solver as part two (one solver for both parts), so it no longer gets the
cheap propagation (not profiled further). The best variant, measured again on 2026-12-19 beside
the reference (`--quick`, real input, load average about 5.5, rough): part one about 7× and part
two about 1.5× faster than the reference, in line with the "before" column.

## History (earlier Rust versions; the last one is the best variant)

| Version | `part_one` | `part_two` |
|---|---|---|
| fixed-point propagation / Gauss–Jordan over string keys (first versions, 2026-12-08) | 492 µs | 4.46 ms |
| byte parser + worklist propagation / union-find + sparse elimination + hand-written `Ratio` with fast paths (2026-12-08) | 53 µs | 104 µs |
| the same with `rustc-hash` and `num_rational::Ratio<i64>` (2026-12-13, A/B under load) | 34 µs | 147 µs |

In short: interning names and eliminating sparsely without touching old rows was the big gain
for part two (about 16×), the union-find another 1.7×, and two fast paths in the hand-written
fractions (no reduction for whole numbers, a 64-bit instead of a 128-bit gcd) 2.1×. Replacing that
type by `num-rational` on 2026-12-13 gave those 2.1× back. (Until the reference rewrite this doc
still described the hand-written type as current, with "no fractions library in `Cargo.toml`",
while the code already used `num-rational`, which the best variant keeps.)

## Result

On our input: the accepted answers, kept in the gitignored `data/answers.txt` (accepted on
adventofcode.com on 2026-12-08). Both are still produced (`tests/answers.rs`).
