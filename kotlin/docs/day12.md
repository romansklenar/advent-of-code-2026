# Day 12: Unfathomable Workshop (Kotlin)

Solution: [`Day12.kt`](../src/commonMain/kotlin/aoc/day12/Day12.kt),
[`Day12Best.kt`](../src/commonMain/kotlin/aoc/day12/Day12Best.kt) · tests:
[`Day12Test.kt`](../src/commonTest/kotlin/aoc/day12/Day12Test.kt) · other languages:
[Rust](../../rust/docs/day12.md), [Go](../../go/docs/day12.md), [Swift](../../swift/docs/day12.md),
[Python](../../python/docs/day12.md), [Elixir](../../elixir/docs/day12.md),
[Elm](../../elm/docs/day12.md), [Ruby](../../ruby/docs/day12.md),
[Rattle](../../rattle/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input lists rooms, each with a one-character name and two square diagrams of the same side n. The **recursive**
one is made of room names, the **mundane** one of walls and empty space, with a door in the middle of each side. The
map starts as the recursive diagram of room `T`. Eight times every name on it is replaced by that room's recursive
diagram, and at last by its mundane one. The answer is the fewest steps (up, down, left, right) from the leftmost to
the rightmost column of that map, which is n¹⁰ cells wide. There is only part one.

Errors:

- no rooms at all (also an empty input), or no way across: no answer;
- a bad title, text outside a room, no room `T`, an unknown or repeated name, a cell other than `#` and `.`, diagrams
  that are not all squares of one odd side: malformed;
- a room that can be crossed through an opening off the middle of a side (see below), or an answer that does not fit a
  `Long`: unsupported.

Blank lines, space around a line and `\r\n` do not matter.

## Solution

- **Naive:** draws the map and searches it breadth-first from the whole left column. It works out the size with
  `timesExact` and refuses more than four million cells before it draws anything, so with eight expansions it only
  answers for diagrams of a single cell. All versions therefore have a form with the number of expansions as a
  parameter, which the tests compare.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A cell is a block of level 0, a
  mundane diagram a block of level 1, and a recursive diagram filled with blocks of one level is a block of the next.
  From outside, a `Block` is only the steps between its four doors. They come from Dijkstra over the doors of its n²
  inner blocks, started from three doors, as the way back is as long. Only the rooms that `T` contains on a level are
  measured.
- **The check:** four doors describe a block only if no other opening on its border leads to one more opening. The
  reference looks at everything that can be reached from each such opening and refuses the input otherwise; dead ends
  are fine. The other ports check the same with a union-find.
- **Best:** the same blocks, almost 6 times faster, with two changes. The search enters doors in a plain queue, and a
  door waits again when a shorter way to it turns up; and all steps are in flat arrays indexed by room number.

Cost of the reference: levels × rooms × three searches over 4n² doors, each with a heap. The queue has a worse bound
(doors × ways between them) that a hostile schematic might approach; the puzzle's mazes have few loops.

**Overflow is not an error at once.** A search also looks at detours, and one of those may leave the range of a `Long`
although the answer fits. Which ones it looks at depends on the order of the search, so `plusExact` would let the
reference and the best version disagree. `addSteps` stops at the largest `Long` instead, and only an answer of that
size is refused. Go, Swift, Rust and Rattle refuse at the first overflow, Ruby has none; the difference shows only on inputs at
the edge of 64 bits.

## What Kotlin and the JVM brought

- **The common standard library has no priority queue** (`java.util.PriorityQueue` is JVM only): `DoorHeap`, 32 lines.
- **`generateSequence(setOf('T')) { … }.take(n)`** lists the rooms of every level without recursion.
- **`when` with guards** (`NORTH if block >= side -> …`) puts the rule for a neighbour in one line per direction.
- **An `inline` function with a lambda** (`forEachNeighbour`, `forEachExit`) serves both the check and the search.
- **Objects cost here:** one `Reached` per heap entry and one array per block. The table below shows how much the heap
  and the objects take together; they were not profiled apart.
- **`+` wraps around silently.** Without the guard in `addSteps` only the tests at the edge of `Long` fail.

## Measurements

One warm call on the real input, parsing included. Kotlin 2.5.0, JDK 25, Apple M4 Pro, versions in turns, three rounds,
load average 5.6 to 6.7 (other agents working), so **provisional**. One round of the best version did not become steady
(2.75 ms) and is left out.

| Version | Time | First call |
|---|---|---|
| naive | refuses | |
| reference | 18.4–18.7 ms | 60–66 ms |
| **best** | **3.1–3.2 ms** | 32–34 ms |

The steps on the way to the best version, in turns with the reference of that time, three rounds, load average 5.4 to
5.5. These were prototypes with `plusExact`:

| Variant | Time | Against the reference |
|---|---|---|
| the reference | 19.1–19.6 ms | |
| a queue in place of the heap, nothing else | 12.2–13.0 ms | 1.5× faster |
| flat arrays, with a heap of two arrays | 5.7–5.8 ms | 3.3× faster |
| flat arrays and a queue | 2.1–2.6 ms | 8× faster |

The best version in the repository is slower than its prototype; the `%` for the ring of the queue is a guess at why.

## Rejected attempts

- **Only the queue** in the reference: a third less time, but no longer the shared algorithm, and just at the 1.5×
  that a version of its own must bring.
- **Flat arrays with a heap:** about twice the time of the queue and about 30 lines more.
- **Not tried:** joining corridors and cutting dead ends before the search, as Swift's notes suggest.

## Tests

`make test FILTER=Day12Test`: the example with zero (40 steps, from the puzzle), one, two and eight expansions; the
real input without expansions against the naive version; a workshop of one cell; a straight way, also just within `Long`
and just beyond; a detour beyond `Long` beside an answer that fits; no way across; openings off the middle, refused
where they connect and fine as dead ends or in an unused room; malformed and empty input; blank lines and `\r\n`; 1 500
seeded random schematics at zero to two expansions, with a check that answers, blocked maps and refusals are all
common; the order of the heap; the accepted answer.

Checked by breaking the code. A step between rooms that costs two, one search too few, no check of the openings, and
overflow ignored or refused at once each fail at least one test. Two gaps showed up this way:

- a heap that ignores the right child still finds the answer, so only the heap's own test fails;
- a queue that never improves a door passed at first, even on the real input. The random schematics had too few
  loops; since they have more, they catch it.
