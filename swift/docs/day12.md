# Day 12: Unfathomable Workshop (Swift)

Solution: [`Day12.swift`](../Sources/AdventOfCode/Day12/Day12.swift) · tests:
[`Day12Tests.swift`](../Tests/AdventOfCodeTests/Day12Tests.swift) · other languages:
[Rust](../../rust/docs/day12.md), [Go](../../go/docs/day12.md),
[Kotlin](../../kotlin/docs/day12.md), [Python](../../python/docs/day12.md),
[Elixir](../../elixir/docs/day12.md), [Elm](../../elm/docs/day12.md),
[Ruby](../../ruby/docs/day12.md), [Rattle](../../rattle/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input lists kinds of rooms. Each has a one-character name and two square diagrams of the same
side n: a **recursive** one (names of rooms) and a **mundane** one (walls and empty space, with one
opening on each side). The map starts as the recursive diagram of room `T`. Eight times every name is
replaced by that room's recursive diagram, at last by its mundane one. The answer is the
fewest steps (up, down, left, right) from the leftmost to the rightmost column of that map, which is
n¹⁰ cells wide. There is only part one.

Errors:

- no rooms at all (also an empty input), or no way across: `noAnswer`;
- text before the first room, a bad title, no room `T`, an unknown or repeated name, a cell other
  than `#` and `.`, diagrams that are not all squares of one odd side: `malformed`;
- a room that can be crossed through an opening off the middle of a side (see below), or steps beyond
  `Int`: `unsupported`.

Blank lines, white space around a line and `\r\n` do not matter.

## Solution

- **Naive:** draw the map and search it breadth-first from the whole left column. It works out the
  size with checked multiplication and refuses more than a million cells before it allocates
  anything, so it never answers with eight expansions, except for diagrams of a single cell. Both
  versions therefore have a form with the number of expansions as a parameter
  (`fewestStepsNaive(_:expansions:)`, `fewestSteps(_:expansions:)`), which the tests compare.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A cell is a
  block of level 0, a mundane diagram a block of level 1, and a recursive diagram filled with blocks
  of one level is a block of the next. From outside, a `Block` is only the 4 × 4 steps between the
  doors in the middle of its sides. They come from Dijkstra over the doors of its n² children
  (`DoorGraph`), started from three doors, as steps are symmetric. A path that leaves a child and
  comes back is covered, because the graph holds all the children. Only rooms that `T` contains on a level
  are computed. The loop goes over the levels, so nothing recurses.
- **The check:** four doors describe a block only if no other opening on its border leads to another
  opening. `hasSideEntrance` groups the doors with a union-find and refuses the input otherwise. Dead
  ends off the middle are allowed.
- **Best = reference:** the attempt below was only about 1.4× faster.

Cost: levels × rooms × three Dijkstras over 4n² doors.

## What Swift brought

- **`Int?` for "no way"** instead of a magic number: `if let steps = block[door, other]` cannot add
  an unreachable distance by mistake. It makes a table entry 16 bytes instead of 8.
- **An enum with raw values** gives names to the doors and numbers to the graph. A `subscript` with two
  parameters makes `blocks[workshop][.west, .east]` read like the question.
- **A `switch` as an expression** computes the neighbour of a door without a mutable variable.
- **`rethrows`:** `forEachNeighbor` serves both the union-find, which cannot fail, and Dijkstra, which
  throws on overflow, without a `try` in the first.
- **There is no heap in the standard library** (it is in the swift-collections package), so about
  30 lines are a hand-written binary heap.
- **A `Block` holds an ordinary array**, allocated on the heap. A fixed-size `InlineArray` would fit the
  4 × 4 steps; not tried, as it should need a newer macOS than this package targets.
- **`UTF8View` slices** are parsed directly; only a title in an error message becomes a `Substring`.

## Measurements

One call, parsing included, Swift 6.4, Apple M4 Pro, load average about 8 (other agents were building),
so **provisional**; medians of three alternating runs of `bench 12`:

| Version | Eight expansions | No expansion |
|---|---|---|
| naive | refuses | 1.05 ms |
| **reference** | **17.4 ms** | 2.03 ms |
| rejected: fewer searches, flat tables | 12.4 ms | not measured |

Without expansions drawing is faster: the reference runs Dijkstra over four doors per cell where the
naive version visits each cell once.

## Rejected attempts

- **A best variant** (about 100 lines): searches only between doors the union-find has connected, one
  table of neighbours for all blocks, `.max` instead of `nil`, reused buffers. 1.4× faster, below the
  1.5× that a second version must bring.
- **Any number of openings per block** (my first version, before reading the shared algorithm): each
  room keeps a list of the openings that lead somewhere, with their positions. It also solves the
  schematics the reference refuses, but it is not the shared algorithm. 18.8 ms against 17.8 ms in one run.
- **Not tried: shrinking the graph.** A count in a script showed that without dead ends and with
  corridors joined, a little over a quarter of the reachable doors remain on the levels above the
  first. It would need a second kind of graph, and finding the dead ends costs time on every level too.

## Tests

`make test FILTER=Day12Tests`: the example with zero (40 steps, from the puzzle), one, two and eight
expansions; the real input without expansions against the naive version; a room of one cell; a straight
corridor; no way across; openings off the middle that connect (refused, while the naive version walks
them), a dead end and an unused room (both fine); malformed and empty input; blank lines and `\r\n`;
a corridor just within `Int` and one beyond it; the order of the heap; 600 seeded random schematics
at zero to two expansions, with a check that answers, blocked maps and refusals are all common.

Checked by breaking the code: a step between rooms that costs two, no check of the side openings, and
one search too few each fail several tests. A heap that ignores the right child failed none, because
Dijkstra then only repeats work; the heap got its own test for that reason.
