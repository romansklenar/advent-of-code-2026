# Day 6: Obscured Airfield (Elm)

Solution: [`Day06.elm`](../src/Day06.elm) · tests: [`Day06Test.elm`](../tests/Day06Test.elm) · other languages:
[Rust](../../rust/docs/day06.md), [Go](../../go/docs/day06.md), [Swift](../../swift/docs/day06.md),
[Kotlin](../../kotlin/docs/day06.md), [Python](../../python/docs/day06.md), [Elixir](../../elixir/docs/day06.md),
[Ruby](../../ruby/docs/day06.md), [Rattle](../../rattle/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Lights form a square grid, each wired to its horizontal and vertical neighbours. A line `ID-ID,ID,…` lists some wires
of one light; neither the order of the lines nor the IDs tell where a light is. Part one: the ID of the light in the
middle. Part two: turn, flip and shift the grid so that lights 1, 2 and 3 come to given points; the answer is where
light 2026 then is, as `x,y`. Neighbours are one unit apart, so a scaled or tilted grid does not fit.

A wire counts once, however often and from whichever end it is listed. Every character up to the space separates lines.
An ID may have a plus sign (`+7`); a minus sign is always read as the dash, so negative IDs are malformed. Errors:

- no wires at all: `NoAnswer`;
- a line that is not such a list, an ID beyond 2⁵³ − 1: `Malformed`;
- wires that are not exactly those of a square grid, also a light wired to itself: `Malformed`;
- an even side in part one; in part two a missing light, or anchors that do not give the wanted light one point:
  `NoAnswer`.

Anchors on one line fit two orientations. There is an answer if both put the wanted light on the same point, that is, if
it is on that line too. This is the contract of Swift and Kotlin with a smaller range of IDs.

## Solution

Both versions turn a `Dict` from each light to the `Set` of its neighbours into a `Grid`, the IDs row by row. They share
the parser, `middle` and `locate`, which tests with fixed answers check.

- **Reference** (`untangle`): the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). The top row starts at
  a corner (two wires) and follows the edge (three wires) to the next corner. Below each light then comes its only
  neighbour without a place. O((lights + wires) · log lights), as `Dict` and `Set` are trees.
- **Naive** (`untangleNaive`): breadth-first distances from two corners on the same side. Their sum gives a light's row,
  their difference its column. It then builds all the wires that such a grid has and compares them with the input. Same
  complexity, but another way to the grid and another check.
- **Best = reference:** no variant was close to twice as fast.

The walk along the edge takes the first light that will do. The check at the end (`isWhole`) makes up for that: side²
lights, each wired to the one above it, or it would not be there; each row wired; and 2 · side · (side − 1) wires in
total. That is as many as the grid has, so none is left to be in a wrong place or to lead from a light to itself.

`locate` tries the eight orientations, a list of functions. One fits if it needs the same shift for all anchors: the
`Set` of the shifts has one element. The points it finds go through a `Set` in the same way.

## What Elm brought

- **Parts and functions are values:** `partTwoWith anchors wanted` makes a part with all its versions, also for the
  anchors of the example; the orientations are a list of lambdas, and `place` returns a whole placement as a function.
- **`case` on the exact shape of a list** says "exactly one" without counting: `[ below ]`, `[ ( x, y ) ]`.
- **`Set.diff neighbours placed` looks right for "the neighbours without a place"** and is a trap: in `elm/core` it
  goes through the second set, which makes the layout quadratic (read in the library, not measured).
- **`Set.size` counts every time.** On a wheel, a hub wired to every light of a rim, the walk along the rim counted the
  hub's wires at each step. Refusing a light with five wires first made that about ten times faster.
- **`Checked` is not needed.** IDs are only compared, points are positions in the grid plus the small constants in the
  code. Swift refuses anchors that overflow; here `partTwoWith` would round them, but no input can cause that.

## Measurements

One warm call on the real input, parsing included, on the quiet VM of [`docs/benchmarks.md`](../../docs/benchmarks.md)
(Node 26.15.1, one version after another):

| Version | Part one | Part two | First call | After elm-optimize-level-2 |
|---|---|---|---|---|
| naive | 18.7 ms | 19.5 ms | 45.0 ms / 48.6 ms | 16.2 ms / 17.8 ms |
| **reference** | **9.59 ms** | **11.0 ms** | 30.4 ms / 33.6 ms | 7.71 ms / 8.35 ms |

Part two also puts the points of all lights into a `Dict`, which probably explains the difference (not measured).

Compared with part one of the reference during development: only the words and numbers take about 17 % of it, the whole
parser, with the `Dict` of `Set`s, about two thirds. So half of the time builds the `Dict` of `Set`s and a third is the
layout with its check. In a profile, warm-up included, `_Utils_cmp`, the generic comparison under every `Dict` and
`Set`, has 30 % of the samples.

Made-up inputs of 69 to 147 kB, a chain, a ring, a star, a ladder, separate squares and the wheel, are all refused at once.

## Rejected attempts

**A `List` of neighbours** in place of each `Set` is at most 10 % faster, but finding a repeated wire walks the list,
which takes quadratic time for a light with thousands of wires. Not tried: numbered lights and an `Array` of neighbours,
as in Go and Swift; the map from IDs would remain, and `Array` is a tree too.

## Tests

`make test FILTER=day06`: the example, every light of it in part two; the puzzle's own anchors on a made-up grid in all
eight orientations; anchors on a line, on one point, too far apart or tilted; missing lights; even sides; empty input;
repeated wires, `\r\n`, signs, the largest ID; malformed lines; a triangle, a ring, a rectangle, a torus, two grids,
lights wired to themselves; in grids of side 2 to 4 every wire removed, every wrong one added, and every wire replaced
by every wrong one; 200 seeded random grids, turned, flipped and shifted, whose middle and points the generator knows;
500 random wirings per part, some broken, on which the versions agree; a grid of side 101 and four wirings of 20 000
lights that must not overflow the stack; the accepted answers.

Checked by breaking the code:

- a top row that may leave the edge: the example, the known random grids and the accepted answers fail;
- no count of the wires, no check of the rows, or no comparison in the naive version: only tests of wrong wirings fail;
- the orientation `( y, x )` or `( x, -y )` missing, in both versions: three tests with known points fail, but not the
  example nor the accepted answers, which need other ones.
