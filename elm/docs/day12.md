# Day 12: Unfathomable Workshop (Elm)

Solution: [`Day12.elm`](../src/Day12.elm), best version: [`Day12/Best.elm`](../src/Day12/Best.elm) · tests:
[`Day12Test.elm`](../tests/Day12Test.elm) · other languages: [Rust](../../rust/docs/day12.md),
[Go](../../go/docs/day12.md), [Swift](../../swift/docs/day12.md), [Kotlin](../../kotlin/docs/day12.md),
[Python](../../python/docs/day12.md), [Elixir](../../elixir/docs/day12.md), [Ruby](../../ruby/docs/day12.md),
[Rattle](../../rattle/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input lists rooms, each with a one-character name and two square diagrams of the same side n. The **recursive**
one is made of room names, the **mundane** one of walls and empty space, with a door in the middle of each side. The
map starts as the recursive diagram of room `T`. Eight times every name on it is replaced by that room's recursive
diagram, and at last by its mundane one. The answer is the fewest steps (up, down, left, right) from the leftmost to
the rightmost column of that map, which is n¹⁰ cells wide. There is only part one.

Errors, as in Swift and Kotlin:

- no rooms at all (also an empty input), or no way across: `NoAnswer`;
- a bad title, text before the first room, no room `T`, an unknown or repeated name, a cell other than `#` and `.`,
  diagrams that are not all squares of one odd side: `Malformed`, also in a room that is not used;
- a room that can be crossed through an opening off the middle of a side, an answer beyond 2⁵³ − 1, or more than
  `maxCells` to measure (only here; all see below): `Unsupported`.

Blank lines, blanks around a line and `\r\n` do not matter.

## Solution

- **Naive:** draws the map and walks from the whole left column at once, one step at a time. It refuses over 200 000
  cells before it draws, so with eight expansions it only answers for diagrams of a single cell. The tests therefore
  use `afterExpansions`, the same part with another number of expansions.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A cell is a block of level 0, a
  mundane diagram a block of level 1, and a recursive diagram filled with blocks of one level is a block of the next.
  From outside, a `Block` is only the steps between its four middle doors. They come from Dijkstra over the doors of
  its n² inner blocks, started from three doors, as the way back is as long. Only the rooms that `T` contains on a
  level are measured.
- **The check:** four doors describe a block only if no other opening on its border leads to one more opening. The
  reference runs the same search from each such opening and refuses the input if it gets to another; dead ends are
  fine. Most other ports do this with a union-find; Kotlin, Python and Elixir look at what is in reach, as
  here.
- **Best:** finds the routes once and then only adds. If a room has no loops, there is exactly one route between two
  of its doors, and it is a fixed list of ways through smaller rooms. From one level to the next only the steps of
  those ways change, not the route, unless other doors are connected than before; then the routes are searched again.
  So a level is one sum per route, and Dijkstra is not needed at all.

The best version keeps no list of visited doors: without loops, a walk that never turns back enters each doorway at
most once, so one that enters more doorways than there are is in a loop. In that case, and where an opening
off the middle leads to another, `solveBest` starts again with the reference. The contract is therefore the same, and
only the time differs. It looks at all rooms, so an unused room with a loop also costs the detour.

Cost of the reference: levels × rooms × three searches over 4n² doors, each O(n² log n). Best: rooms × 4n walks for
each time the routes are searched, then levels × length of all routes.

**The range of numbers.** On the real input no search leaves 2⁵³ − 1, not even on a detour (checked with an `addSteps`
that crashes there). On others a detour may, although the answer fits. As in Kotlin, `addSteps` then stops at 2⁵³, and
only an answer of that size is refused.

**The limit.** `maxCells` = 200 000 counts the cells of one diagram of every room, once per level. Made-up schematics of
open rooms, all loops, take some seconds just below it (sides 19 to 99), and more than twice as long without it.
The real input is well below it. It holds for the best version too, although that is fast without loops.

## What Elm brought

- **No priority queue in elm/core or core-extra.** A `Set ( steps, door )` keeps the order, but has no function for its
  first element: `Set.toList` copies the whole set each time. The module `Heap`, a leftist heap of about 40 lines without
  its comments, is 2.2× faster here.
- **Tuples as keys are slow.** A door is `( ( row, column ), direction )`. In a profile of the reference `_Utils_cmp`,
  the generic comparison that `Dict` calls, has 55 % of the samples. The best version packs a way into an `Int`.
- **Modules cannot import each other**, and the parser is in `Day12.elm`, which lists the best version. So
  `Day12.Best` takes the parsed rooms.

## Measurements

One warm call on the real input, parsing included, on the quiet VM of [`docs/benchmarks.md`](../../docs/benchmarks.md)
(Node 26.15.1, one version after another):

| Version | Part one | First call | After elm-optimize-level-2 |
|---|---|---|---|
| naive | refuses |  |  |
| **reference** | **1.19 s** | 1.30 s | 1.07 s |
| **best** | **25.2 ms** | 61.6 ms | 17.6 ms |

Best is about 47 times faster. The best versions of the other ports still search on every level.

## Rejected attempts

- **A plain queue** made Kotlin's reference 1.5× faster. Here it gained 5 %, probably because comparing keys in the `Dict` costs far more than the heap, and it has a worse bound on unfavourable inputs.
- **`a - b <= 0` for `a <= b`** in the heap, so that Elm compiles it to a plain comparison: 1.14 s instead of 1.17 s, too
  little for an odd-looking line.
- **The same number of arguments in both variants of `Heap`,** filled up with `()`, so that V8 sees one shape: 1.10 s with
  both tricks. Still too little for what it costs the reader.
- **Not tried:** flat arrays and packed keys with a search on every level, the way of Kotlin's best version. Adding up
  fixed routes does less work.

## Tests

`make test FILTER=day12`: the example with zero (40 steps, from the puzzle), one and eight expansions; a workshop of
one cell; a straight way, also just within the range and just beyond; a dead end beyond the range beside an answer
that fits; loops with ways of different lengths; no way across; openings off the middle, refused where they connect,
also only on the level above, and fine as dead ends or in an unused room; malformed and empty input; blanks and
`\r\n`; 980 seeded random schematics at zero to eight expansions, with and without loops and side openings; the
limit; the accepted answer. One test makes sure that best answers the example itself, as a needless fall back would only
show in the time. A room named `.` caught a mistake in best: it took that room for an empty cell and kept its routes.

Checked by breaking the code; each fails at least one test:

- reference: no check of the openings; one search too few; the heap in the wrong order; a plain `+`, which only the
  straight way beyond the range notices;
- best: routes never searched again, which only random schematics notice; no check of the openings; a loop taken for
  the end of a walk; a limit so small that it always falls back.
