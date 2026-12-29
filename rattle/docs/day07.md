# Day 7: Lava Flows (Rattle)

Solution: [`day07/src/main.rt`](../day07/src/main.rt) · other languages:
[Rust](../../rust/docs/day07.md), [Go](../../go/docs/day07.md), [Swift](../../swift/docs/day07.md),
[Kotlin](../../kotlin/docs/day07.md), [Python](../../python/docs/day07.md),
[Elixir](../../elixir/docs/day07.md), [Elm](../../elm/docs/day07.md),
[Ruby](../../ruby/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line places a named location (capital letters) in one of three ways: at absolute coordinates,
at a signed offset (`+17,-161`) from another location, or exactly halfway between two others. Many
lines are unrelated, and a location may be stated more than once. Part one asks for the coordinates
of `SHOVEL`. Part two asks for the coordinates of `X`. `X` is never placed directly: it only follows
from a midpoint statement read backwards, and the locations around it depend on each other in
cycles.

Edge cases:

- Statements that contradict each other, anywhere in the input: `Error::Input`.
- A wanted location that the statements do not determine, or never mention (an empty input
  included): `Error::NoAnswer`.
- A wanted location that is not at integer coordinates, or arithmetic beyond `i64`:
  `Error::Unsupported`.

The answer is printed as `x,y`.

## The Rattle solution

Every statement is a linear equation over the locations (`Z = p`, `Z - B = d`, `2Z - A - B = 0`);
x and y share the coefficients, so the right-hand side is a point. Coefficients are exact
fractions (a midpoint can give a half, a cycle thirds) with checked `i64` arithmetic.

The equations go one by one into the reference algorithm of
[`docs/algorithms.md`](../../docs/algorithms.md), a **sparse forward elimination with lazy
back-substitution** (the Ruby port's scheme), shared by both parts. A new row is brought up to date
against the pivots so far and picks a pivot, preferring a ±1 coefficient; older rows are not
touched, so a reader brings a row up to date first, in place, along an explicit stack (a chain of
stale rows can be long; a test walks one of 3000). A row only mentions pivots newer than itself,
so this terminates. `0 = c` with `c != 0` anywhere is a contradiction (`Error::Input`). The wanted
location is determined when its up-to-date pivot row has a single entry. The scheme is the only
one measured linear on an adversarial chain (`ruby/docs/day07.md`).

Best variant: best = reference, no `best.rt`. Times: [`docs/benchmarks.md`](../../docs/benchmarks.md).
Rejected:

- Deduction sweeps, then a dense Gauss–Jordan over the wanted location's component: O(u³) for u
  unknowns, and it missed contradictions outside that component (about 10× slower whole-process).
- An incremental sparse Gauss–Jordan that subtracted each new pivot from every older row at once,
  found by scanning every row: about 3.5× slower warm than the lazy scheme.

The second test example (`data/examples/07-2.txt`) is our own: `X` only follows from a location
defined twice, that location is at a half-integer position, and two locations define each other.
Its expected values were worked out by hand.

## Rattle notes

- Signs are parsed by hand rather than relying on `parse` to accept a leading `+`.
- `while let` over a stack, `checked_neg`, `#[derive(Clone, Copy, PartialEq)]` on a struct,
  `Vec::retain`, `last_mut` and a `match` on a pair of `Option`s with guards all work.
- The proved build (`scripts/check.sh`, compiler `3237c14`, `o3 = True`) gives a verdict with no
  contract and no proof by hand; its tests pass under `rattle_test` and both answers match
  `data/answers.txt`.
