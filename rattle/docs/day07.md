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

The equations go one by one into a **sparse forward elimination with lazy back-substitution**
(the Ruby port's scheme), used by both parts:

- A row is a list of `(location, coefficient)` pairs sorted by location, plus the right-hand side.
- A new equation is brought up to date against the pivots so far (below), so it mentions free
  locations only. It then picks a pivot, a ±1 coefficient where there is one (dividing by it keeps
  integers integers), and is divided by its coefficient there. The older rows are **not** touched.
- So a pivot row has none of the pivots that existed when it was added, but may mention pivots
  added later. Whoever reads a row brings it up to date first (`substitute_pivots`): every pivot
  it mentions, except its own, is replaced by that pivot's row, which is itself brought up to date
  first, in place, so the next reader finds it done. A row only mentions pivots newer than itself,
  so this cannot go round in a circle; an explicit stack of rows replaces recursion, since a chain
  of stale rows can be long (a test walks one of 3000).
- An equation that reduces to `0 = c` with `c != 0` is a contradiction, wherever it is in the
  system: `Error::Input`. A redundant one (`0 = 0`) stays behind as an empty row.
- The wanted location is determined when its pivot row, brought up to date, has a single entry;
  its right-hand side is then the location.

**Changed for the same-algorithm benchmark** ([`docs/algorithms.md`](../../docs/algorithms.md)):
the previous version was an incremental Gauss–Jordan elimination: each new pivot was subtracted
at once from every older row that mentioned it, found by scanning every row (O(rows) per pivot).
The lazy scheme is the reference for every port, as the only one measured linear on an adversarial
chain (`ruby/docs/day07.md`); on our input every scheme is fast, so the run time hardly changes.

| Version | Run time (`scripts/local.sh`) |
|---|---|
| deduction + dense elimination | 242 ms (median of 3) |
| sparse incremental Gauss–Jordan, scanning every row | 24 ms (median of 3); 24–29 ms (3 runs, 2026-12-19, load 4.1–4.5) |
| forward elimination, lazy back-substitution | 24 ms (3 runs, 2026-12-19, load 4.3–4.9) |

These are whole-process times on the real input from `scripts/local.sh`: the unproved Rattle build
in an x86-64 Docker container under Rosetta, load average about 4 (other
sessions were working at the same time). A program that does almost nothing takes about 20 ms
there. Before that, the first version was two steps: deduction sweeps (solve each statement for
its last unknown location) and then a dense Gauss-Jordan over the unknowns connected to the wanted
location, which was O(u^3) for u unknowns and dominated the run time; it only reported
contradictions inside the wanted location's component.

**Best variant:** best = reference, no `best.rt`. Warm, the lazy scheme is about 3.5× faster than
the incremental Gauss–Jordan that scanned every row: 0.31–0.32 ms per part against 1.10–1.12 ms
(warm `dayNN --bench` on the real input, the Rattle compiler at `-O3` without proofs in x86-64 Docker under Rosetta, old and new builds alternating, 2026-12-19, load 3.0–3.7; a proxy, not the proved builds on the VM); `rustc -O` agrees (0.28 ms against 0.79 ms). The whole-process times above hide this
behind Rosetta's start-up.

The second example in the tests (`data/examples/07-2.txt`) is not from the puzzle text. In it,
`X` only follows from a location defined twice, that location is at a half-integer position, and
two locations define each other. Its expected values were worked out by hand.

## Rattle notes

- Signs are parsed by hand. `"+17".parse::<i64>()` works in Rust, but Rattle's `parse` may not
  accept a leading `+`.
- The code uses `Option::ok_or_else` with a function name, `while let` over a stack, `checked_neg`,
  `#[derive(Clone, Copy, PartialEq)]` on a struct, a tuple type alias, `HashMap<String, usize>`,
  `Vec::retain`, `last_mut`, sorting tuples and a `match` on a pair of `Option`s with guards.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the Gauss–Jordan version got a
  verdict (`scripts/check.sh`, 2026-12-19), so Rattle proved it safe (no undefined behaviour) with
  no contract and no proof by hand. The lazy version builds with the Rattle compiler without proofs
  (`scripts/local.sh`), its tests pass there and both answers match `data/answers.txt`; its proved build (`scripts/check.sh`, 2026-12-19) gives a verdict, its tests pass under `rattle_test`, and every answer matches.
- Run time on the real input with the Gauss–Jordan version: 6 ms for the whole process (before
  the review against the other ports: 309 ms), one run each on a 32-vCPU x86-64 cloud VM;
  provisional, not a benchmark.
