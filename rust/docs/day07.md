# Day 7: Lava Flows

Solution: [`src/bin/07.rs`](../src/bin/07.rs) · benchmark: [`benches/day07.rs`](../benches/day07.rs) ·
other languages: [Go](../../go/docs/day07.md), [Swift](../../swift/docs/day07.md),
[Kotlin](../../kotlin/docs/day07.md), [Python](../../python/docs/day07.md),
[Elixir](../../elixir/docs/day07.md), [Elm](../../elm/docs/day07.md),
[Ruby](../../ruby/docs/day07.md), [Rattle](../../rattle/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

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

Our answers are in the gitignored `data/answers.txt` (checked by `tests/answers.rs`).

## Input contract (shared with the Go and Rattle ports)

Words are separated by any whitespace; blank lines are skipped. A line is exactly one of the three
forms above; names are capital letters only; coordinates and offsets are `i64` integers with an
optional `+` or `-`. Anything else is malformed. The answer is `None` when the input is malformed,
any two lines contradict each other (anywhere, even far from the wanted point), the wanted name is
missing or not determined, its coordinates are not whole numbers, or a number overflows `i64`.

Since every line is an equation, a midpoint between grid points that clashes with a direct location,
or a line referring to itself with a non-zero offset, makes the input contradictory. A coordinate of
`i64::MIN` can overflow when it is negated during substitution, which also gives `None` (the Go port
reports an overflow there).

## Reference algorithm (`part_one`, `part_two`)

The algorithm every port shares ([`../../docs/algorithms.md`](../../docs/algorithms.md)): the Ruby
port's forward elimination with ±1 pivots and lazy back substitution, one solver (`locate`) for
both parts, in checked `i64` fractions (`Frac`: overflow or division by zero is `None`).

Each line is a linear equation over the locations, with one set of coefficients for both
coordinates and a right-hand side `[x, y]`:

| Line | Equation |
|---|---|
| `Z is at p` | `Z = p` |
| `Z is d from A` | `Z − A = d` |
| `Z is between A and B` | `2Z − A − B = 0` |

**Forward elimination (`eliminate`).** Each new equation gets every existing pivot substituted; if
nothing is left, the right-hand side must be zero. Otherwise a name with coefficient ±1 becomes the
pivot (so most coefficients stay integers), else the first name.

**Lazy back substitution (`substitute_pivots`).** A pivot row may mention pivots added after it.
Before such a row is used it is brought up to date in place, so each row is updated at most once
per staleness and the next reader finds it done. This keeps the scheme linear on the adversarial
chain in `ruby/docs/day07.md`, where Gauss–Jordan variants that touch every row per pivot are
quadratic.

**Reading the answer.** The wanted name must be a pivot whose up-to-date row contains only itself;
its right-hand side is the answer if both coordinates are whole numbers.

**Naive twins** (`part_one_naive`, `part_two_naive`, via `locate_naive`): the same parser and
fractions, textbook Gauss–Jordan elimination (each new pivot is eliminated from all earlier rows).

## Best variant (`best::part_one_best`, `best::part_two_best`)

The earlier optimised version (`git show 90e72ff:rust/src/bin/07.rs`, notes in
`git show 90e72ff:rust/docs/day07.md`):

- a byte parser by words (`Rules::parse`) that interns every name once (names of up to 8 bytes as
  a `u64` key of an `FxHashMap`), so the solvers index plain `Vec`s;
- **part one:** dependency-driven forward propagation (`resolve`): each rule is evaluated exactly
  once, when its last input becomes known, which is also the conflict check;
- **part two:** a weighted union-find (`Groups`) for `at` and `from` lines, which only fix integer
  differences, then sparse forward elimination (`Eliminator`) of the `between` lines over group
  roots in `num_rational::Ratio<i64>`, with one back substitution at the end.

Where it differs from the reference:

- part one answers by propagation, not by the linear system: a midpoint between grid points is
  "unknown", a line referring to itself is ignored, a name found only backwards stays unknown, and
  a contradiction counts only once both sides are known. Where both answer, they agree;
- names are any words without spaces; numbers have at most 18 digits;
- part two solves the same system as the reference, with `num-rational` and `FxHashMap`, both
  outside the reference's rules.

## Tests

`cargo test --bin 07`: both examples, determined and undetermined locations (duplicates, cycles,
backwards through offsets and midpoints, cases that need elimination), contradictions, the parser
contract, overflow, a long chain of stale rows, the fraction type, and random systems where the
reference and the naive twin must agree for every name. `best::tests` add propagation and parser
cases and compare with the naive twins on random inputs (part one wherever both answer).

## Benchmark

`cargo bench --bench day07` checks naive == reference == best, then times the three part-one
functions on the input and the three part-two functions on the input (in CI on the examples, with
`07-2.txt` for part two, the only one with an `X`).

`--quick`, real input. "Before" is the Rust-only algorithm, now the best variant, with its old
naive twins (2026-12-19, load average about 6.6); "after" is the reference with today's naive twins,
measured while other agents were busy (load average 13–46), so only the ratios within a column are
reliable:

| Function | before (now the best variant) | after (reference) |
|---|---|---|
| `part_one` | 34.5 µs | 243 µs |
| `part_two` | 147 µs | 241 µs |
| `part_one_naive` / `part_two_naive` | 321 µs / 3.15 ms | 1.77 / 1.73 ms |

Part one now uses the same solver as part two, so it no longer gets the cheap propagation. Measured
again side by side (load average about 5.5, rough) the best variant was about 7× faster in part one
and about 1.5× in part two.

## History (earlier Rust versions; the last one is the best variant)

| Version | `part_one` | `part_two` |
|---|---|---|
| fixed-point propagation / Gauss–Jordan over string keys (first versions, 2026-12-08) | 492 µs | 4.46 ms |
| byte parser + worklist propagation / union-find + sparse elimination + hand-written `Ratio` with fast paths (2026-12-08) | 53 µs | 104 µs |
| the same with `rustc-hash` and `num_rational::Ratio<i64>` (2026-12-13, A/B under load) | 34 µs | 147 µs |

Interning names and eliminating sparsely without touching old rows was the big gain for part two
(about 16×), the union-find another 1.7×, and two fast paths in the hand-written fractions (no
reduction for whole numbers, a 64-bit instead of a 128-bit gcd) 2.1×. Replacing that type by
`num-rational` on 2026-12-13 gave those 2.1× back.
