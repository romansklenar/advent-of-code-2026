# Day 7: Lava Flows (Rattle)

Solution: [`day07/src/main.rt`](../day07/src/main.rt) · other languages:
[Rust](../../rust/docs/day07.md), [Ruby](../../ruby/docs/day07.md), [Go](../../go/docs/day07.md)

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

Coordinates are exact fractions: an `i64` numerator and denominator, reduced by gcd, with every
operation checked. A midpoint can be a half, and a cycle can give thirds.

Every statement is a linear equation over the locations: `Z = p`, `Z - B = d` or `2Z - A - B = 0`.
x and y share the coefficients, so the right-hand side is a point. A repeated name is merged
(`A is between A and B` is `A - B = 0`).

The equations go one by one into an **incremental sparse Gauss-Jordan elimination**, used by both
parts:

- A row is a list of `(location, coefficient)` pairs sorted by location, plus the right-hand side.
- Every pivot row has coefficient 1 at its pivot and no other pivot. So a new equation is reduced
  only by the pivots among its own terms; the subtracted rows bring in free locations only.
- What is left picks a pivot, a ±1 coefficient where there is one (dividing by it keeps integers
  integers), is divided by it and is subtracted from the older rows that mention the pivot.
- An equation that reduces to `0 = c` with `c != 0` is a contradiction, wherever it is in the
  system: `Error::Input`.
- A location is determined when its pivot row has a single entry; its right-hand side is then the
  location.

The rows stay short on the real input (a few entries each), so the whole elimination takes a few
milliseconds. It replaced a two-step version: deduction sweeps (solve each statement for its last
unknown location) and then a dense Gauss-Jordan over the unknowns connected to the wanted location,
which was O(u^3) for u unknowns and dominated the run time. That version only reported
contradictions inside the wanted location's component.

| Version | Run time (`scripts/local.sh`, median of 3) |
|---|---|
| deduction + dense elimination | 242 ms |
| sparse incremental Gauss-Jordan | 24 ms |

These are whole-process times on the real input from `scripts/local.sh`: the unproved Rattle build
in an x86-64 Docker container under Rosetta on an Apple M4 Pro, three runs each, load average about
4 (other sessions were working at the same time). A program that does almost nothing (day 08) takes
about 20 ms there, so day 07 is now about 5 ms above that floor.

The second example in the tests (`data/examples/07-2.txt`) is not from the puzzle text. In it,
`X` only follows from a location defined twice, that location is at a half-integer position, and
two locations define each other. Its expected values were worked out by hand.

## Rattle notes

- Signs are parsed by hand. `"+17".parse::<i64>()` works in Rust, but Rattle's `parse` may not
  accept a leading `+`.
- The code uses `Option::ok_or_else` with a function name, `checked_neg`,
  `#[derive(Clone, Copy, PartialEq)]` on a struct, a tuple type alias, `HashMap<String, usize>`,
  `Vec::retain`, `last_mut`, sorting tuples and a `match` on a pair of `Option`s with guards.
- Rattle build (compiler at commit `3237c14`, `o3 = True`), before this rewrite: the program got a
  verdict, so Rattle proved it safe (no undefined behaviour) with no contract and no proof by hand,
  and the binary that runs is the verdict's. Its tests passed under `rattle_test`, and both answers
  matched `data/answers.txt`. The rewrite has been built only without proofs (`scripts/local.sh`)
  so far; the proofs have not been re-run.
- Run time on the real input, measured before this rewrite: 309 ms for the whole process, one run
  on a 32-vCPU x86-64 cloud VM; provisional, not a benchmark.
