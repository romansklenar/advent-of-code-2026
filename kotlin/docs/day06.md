# Day 6: Obscured Airfield (Kotlin)

Solution: [`Day06.kt`](../src/commonMain/kotlin/aoc/day06/Day06.kt) · tests:
[`Day06Test.kt`](../src/commonTest/kotlin/aoc/day06/Day06Test.kt) · other languages:
[Rust](../../rust/docs/day06.md), [Go](../../go/docs/day06.md), [Swift](../../swift/docs/day06.md),
[Python](../../python/docs/day06.md), [Elixir](../../elixir/docs/day06.md),
[Elm](../../elm/docs/day06.md), [Ruby](../../ruby/docs/day06.md),
[Rattle](../../rattle/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Lights form a square grid, each wired to its horizontal and vertical neighbours. A line `ID-ID,ID,…` lists some wires
of one light; neither the order of the lines nor the IDs tell where a light is. Part one: the ID of the light in the
middle. Part two: turn, flip and shift the grid so that lights 1, 2 and 3 come to given coordinates; the answer is
where light 2026 then is, as `x,y`. Neighbours are one unit apart, so a scaled or tilted grid does not fit.

A wire counts once, however often and from whichever end it is listed. Every character up to the space separates
lines, and an ID may have a sign (`+7`), as in Swift but not in Go and Rust. Errors:

- no wires at all: no answer;
- a line that is not such a list, an ID that does not fit a `Long`, a light wired to itself: malformed;
- wires that are not exactly those of a square grid: malformed;
- an even side in part one; in part two a missing light, or anchors that do not give the light one place: no answer.

Anchors on one line fit two orientations. There is an answer only if both put the wanted light on the same point, that
is, if it lies on that line too.

## Solution

Both versions produce a `Grid`, the IDs row by row, which finds the middle and places the lights. They share that and
the parser; tests with known answers check those two.

- **Reference** (`untangle`): the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). The top row starts at
  a corner (two wires) and follows the edge (three wires) to the next corner. Below each light then comes its only
  neighbour without a place. O(lights + wires).
- **Naive** (`untangleNaive`): breadth-first distances from two corners on the same side. Their sum gives a light's row,
  their difference its column. It then builds the set of all wires that such a grid has and compares it with the input.
- **Best = reference:** a part takes about a third of a millisecond.

The reference picks the first neighbour that will do and does not ask whether there was another. Its check at the end
makes up for that: side² lights have a place, each is wired to the one above it, the lights of each row are wired, and
there are 2 · side · (side − 1) wires in total. That is as many as a grid has, so none is left to be in a wrong place.

`Grid.locate` tries the eight orientations, written out as a list of functions. One fits if it needs the same shift
for all three anchors.

## What Kotlin and the JVM brought

- **Objects that refer to each other.** A `Light` holds its neighbours directly, so the map from IDs is needed only
  while reading. Numbering the lights, as Go and Swift do, was no faster (below).
- **Destructuring in lambdas:** `{ (x, y) -> Point(-y, x) }` reads like the rule, so the eight orientations need neither
  matrices nor a loop over turns and flips.
- **`distinct().singleOrNull()` and `mapNotNull`** say "all the same" and "those that fit"; `?: noAnswer(…)` handles the
  rest in the same line.
- **`first { }` throws `NoSuchElementException`,** a crash on wiring without a corner. `find { } ?: notAGrid()` is as
  short and gives the right error.
- **`split` keeps empty pieces,** so `1-2,` and `1--2` turn out malformed without a check of their own.
- **`HashMap` has no order to rely on:** the lights are also kept in a list, in the order of the input, and the search
  for a corner goes through that.
- **Overflow is no topic here.** IDs are only compared, and points are positions in the grid plus the small coordinates
  in the code. Only the counts of lights and wires are compared as `Long`.

## Measurements

One warm call on the real input, parsing included, two rounds in turns, each version in its own process. Kotlin 2.5.0,
JDK 25, Apple M4 Pro, load average 5.0 to 5.5 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 1.62–1.64 ms | 1.63–1.67 ms | 20–21 ms |
| **reference** | **346–355 µs** | **323–324 µs** | 12–13 ms |

Part one is not really slower than part two: in the series below the same part one took 327–328 µs.

Steps and variants of part one, measured in turns with it, two rounds, load average 5.1 to 5.5:

| Measured | Time |
|---|---|
| **the reference** | **327–328 µs** |
| only the parser | 159–160 µs |
| parser and connected lights | 277–280 µs |
| parser and numbered lights, no layout | 294–300 µs |
| the reference with numbers read straight from the text | 182–186 µs |

By subtraction, about half of the time is parsing, 120 µs the map and the lights, and 50 µs the layout with its check.

## Rejected attempts

- **Numbers read straight from the text** make the whole part 1.8× faster, probably because no strings are built (not
  profiled). That takes a hand-written parser of some thirty lines in place of ten, and the part is already below the
  millisecond from which the README allows a best version.
- **Numbered lights,** an `IntArray` of neighbours for each, instead of objects: 6 % slower up to that point, and
  harder to read. The variant was written quickly; a flat array without boxed numbers was not tried.

## Tests

`make test FILTER=Day06Test`: the example, and every light of it in part two; even sides; empty input; missing lights;
anchors on a line, on one point, too far apart, scaled or tilted; repeated wires, blank lines, `\r\n`; malformed lines;
IDs near the largest `Long`; a ring, a torus, a star, two grids, rectangles; in grids of side 2 to 4 every wire removed,
every wrong one added, and every wire replaced by every wrong one; 300 seeded random grids, turned, flipped and shifted,
whose middle and points the generator knows; 3 000 random wirings on which the versions agree; the accepted answers.

Checked by breaking the reference or the shared code:

- a top row that may leave the edge: the example, the random grids and the accepted answers fail;
- no check of the rows, or no count of the wires: only the test with one wrong wire fails;
- one orientation missing: the example and the random grids fail, but not the accepted answers.
