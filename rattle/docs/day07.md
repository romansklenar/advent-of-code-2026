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

- Statements that contradict each other: `Error::Input`.
- A wanted location that the statements do not determine: `Error::NoAnswer`.
- A wanted location that is not at integer coordinates, or arithmetic beyond `i64`:
  `Error::Unsupported`.

The answer is printed as `x,y`.

## The Rattle solution

Coordinates are exact fractions: an `i64` numerator and denominator, reduced by gcd, with every
operation checked. A midpoint can be a half, and a cycle can give thirds.

1. **Deduction.** Each statement is a linear relation. Once all but one of its locations are known,
   the last one follows, in any direction: an offset gives its base back, and a midpoint plus one
   end gives the other end (`2m - a`). The statements are swept until nothing changes, which costs
   O(statements x sweeps). This resolves part one.
2. **Elimination.** Part two still leaves the wanted location unknown. The statements that still
   have unknowns and are connected to it then become a linear system over those unknowns.
   - The known locations move to the right-hand side. x and y share the coefficients, so the
     right-hand side is a point.
   - Gauss-Jordan elimination over fractions reduces the system. The wanted location is determined
     when its pivot row has no free column.
   - A leftover row `0 = c` with `c != 0` is a contradiction.

   On the real input the system has several hundred unknowns, so the dense elimination dominates:
   about 75 ms with `rustc -O`. Elimination is O(u³) for u unknowns in the component.

The second example in the tests (`data/examples/07-2.txt`) is not from the puzzle text. In it,
`X` only follows from a location defined twice, that location is at a half-integer position, and
two locations define each other. Its expected values were worked out by hand.

## Rattle notes

- Signs are parsed by hand. `"+17".parse::<i64>()` works in Rust, but Rattle's `parse` may not
  accept a leading `+`.
- The code uses `Option::ok_or_else` with a function name, `checked_neg`,
  `#[derive(Clone, Copy, PartialEq)]` on a struct, a tuple type alias and `HashMap<String, usize>`.
- TODO after the Rattle build: the verdict, build and run times (the elimination is the hot spot).
