# Day 6: Obscured Airfield (Swift)

Solution: [`Day06.swift`](../Sources/AdventOfCode/Day06/Day06.swift) · tests:
[`Day06Tests.swift`](../Tests/AdventOfCodeTests/Day06Tests.swift) · other languages:
[Rust](../../rust/docs/day06.md), [Go](../../go/docs/day06.md),
[Kotlin](../../kotlin/docs/day06.md), [Python](../../python/docs/day06.md),
[Elixir](../../elixir/docs/day06.md), [Elm](../../elm/docs/day06.md),
[Ruby](../../ruby/docs/day06.md), [Rattle](../../rattle/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Lights form a square grid, each wired to its horizontal and vertical neighbours. A line
`ID-ID,ID,…` lists some wires of one light; the order of the lines and the IDs say nothing about
the layout. Part one: the ID of the light in the middle. Part two: turn, flip and shift the grid so
that lights 1, 2 and 3 are at given points; the answer is the point `x,y` of light 2026. Neighbours
are one unit apart, so a scaled or tilted placement does not count.

Errors, in this order:

- no wires (an empty or blank input): `noAnswer`;
- a line that is not such a list, an empty item, an ID that does not fit an `Int`: `malformed`;
- wires that do not form exactly a square grid (a wire missing, extra or in the wrong place, a light
  wired to itself, a grid that is not square): `malformed`;
- an even side in part one; in part two a missing light, anchors that fit no placement, or
  placements that disagree on the wanted light: `noAnswer`.

A wire listed twice, or from both ends, counts once, as in the other ports. IDs are read by
`Int(_:)`, so `+7` and `07` are light 7.

## Solution

`Wiring` parses the lines and numbers the lights in order of appearance, `Grid` holds the point of
each light. The versions differ only in how they find the points.

- **Reference** (`layOut`): the shared algorithm of [`algorithms.md`](../../docs/algorithms.md).
  Start at a corner (two wires), follow the edge (at most three wires) to the next corner: that is
  the top row. Every later light is the only neighbour not yet placed of the light above it.
  O(lights + wires).
- **Naive** (`layOutNaive`): breadth-first distances from three corners. A light's distances to the
  two ends of the top row differ by an amount that depends only on its column; the third corner gives
  the row in the same way. Same complexity, but independent of the order of placing.
- **Best = reference:** a part takes less than a millisecond, nearly all of it parsing.

Neither layout asks whether its choices were forced or its distances make sense. `Grid.init` checks
the result instead: side² lights on different points of the square, 2 · side · (side − 1) wires, and
each wire between adjacent points. There are only that many adjacent pairs, so then no wire can be
missing or extra. Conversely, in a real grid both layouts succeed, so they accept the same inputs.

`locate` tries the four turns with and without a flip. The first anchor gives the shift, the
others must then fit. The points found go into a `Set`: one element is the answer.

## What Swift brought

- **Checks in the initialiser of a struct.** A `Grid` exists only if the wires are a grid, so
  `middle` and `locate` need no checks of their own.
- **Local functions that capture variables** (`light`, `placeNeighbour`) keep the bookkeeping of
  "seen" and "placed" in one place without another type.
- **`split` drops empty pieces by default.** Without `omittingEmptySubsequences: false`, `7--8` and
  `7-8,` would pass as valid.
- **IDs only in the parser.** The Dictionary maps an ID to a small number once per mention;
  everything after it indexes arrays. IDs are never used as an index, so any `Int` is fine.
- **Operators can throw.** `+` and `-` of two points use the checked `adding` and `subtracting`, so
  `$1 + shift` stays readable. Only anchors near the ends of `Int` overflow, and the puzzle's do not;
  a turn that overflows is refused (`unsupported`) even if another one would fit.
- **The type checker gives up on small things.** A test line with a closure returning two tuples of
  `/`, `%` and `+` did not compile "in reasonable time" and had to be split.

## Measurements

One call on the real input, parsing included, `bench 6`, four runs. Swift 6.4, Apple M4 Pro, load
average 8 to 14 (other agents building), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive | 760–789 µs | 725–792 µs |
| **reference** | **719–777 µs** | **709–796 µs** |

The two versions are equal within the noise: they share the parser, and in a short profile about
97 % of the samples under `layOut` were in `Wiring.init`. Below it the samples were spread over the
splitting, the Dictionary (hashing, growing) and `Int(_:)`, with no single hot spot.

## Rejected attempts

- **First version:** a Dictionary from ID to a `Set` of neighbours and another from ID to position.
  It force-unwrapped its lookups, so wiring that is no grid would have trapped. Numbering
  the lights removed both Dictionaries after the parser. Its warm time was not measured.

Not tried: a hand-written byte parser and a flat array with four neighbours per light, as in Rust's
best variant. The reference is under the millisecond from which the README allows a best version.

## Tests

`make test FILTER=Day06Tests`: the example, and every light of it in part two; even sides; empty
input; anchors on a line, on one point, scaled, or missing; repeated wires, blank lines, `\r\n`;
malformed lines; the largest ID; anchors that overflow; a triangle, a ring, a torus, separate pieces; in a 4 × 4 grid every
wire removed, every possible wire added, and every wire moved to every wrong place; 300 seeded
random grids, turned, flipped and shifted, whose middle and points the generator knows.

Checked by breaking the code: a top row that may leave the edge, a layout with a wrong row, no flip,
no count of the wires and no adjacency check each make tests fail.

Part two has no answer on the example (it has no light 2026), so without the real input
`bench --check` only compares that both versions say so.
