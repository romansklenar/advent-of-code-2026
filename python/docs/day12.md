# Day 12: Unfathomable Workshop (Python)

Solution: [`aoc/day12.py`](../aoc/day12.py), [`aoc/day12_best.py`](../aoc/day12_best.py) · tests:
[`tests/test_day12.py`](../tests/test_day12.py) · other languages: [Rust](../../rust/docs/day12.md),
[Go](../../go/docs/day12.md), [Swift](../../swift/docs/day12.md), [Kotlin](../../kotlin/docs/day12.md),
[Elixir](../../elixir/docs/day12.md), [Elm](../../elm/docs/day12.md), [Ruby](../../ruby/docs/day12.md),
[Rattle](../../rattle/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input lists rooms. Each has a one-character name and two square diagrams of the same side n: a **recursive** one
made of room names, and a **mundane** one of walls and floor with a door in the middle of each side. The map starts as
the recursive diagram of room `T`. Eight times every name on it is replaced by that room's recursive diagram, and at
last by its mundane one. The answer is the fewest steps (up, down, left, right) from the leftmost to the rightmost
column of that map, which is n¹⁰ cells wide. There is only part one.

Errors:

- no rooms at all (also an empty input), or no way across: `NoAnswer`;
- a bad title, text outside a room, no room `T`, an unknown or repeated name, a cell other than `#` and `.`, diagrams
  that are not all squares of one odd side: `Malformed`;
- a room of the workshop that can be crossed through an opening off the middle of a side (see below): `Unsupported`.

Blank lines, blanks around a line and `\r\n` do not matter.

## Solution

- **Naive:** draws the map and searches it breadth-first from the whole left column. It works out the size first and
  refuses more than a million cells before it draws anything. With eight expansions it therefore only answers for
  diagrams of a single cell, so every version takes the number of expansions as a second parameter, and the tests
  compare them on few expansions.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A cell is a block of level 0, a
  mundane diagram a block of level 1, and a recursive diagram filled with blocks of one level is a block of the next.
  All that counts of a block is the fewest steps between the doors in the middle of its sides. They come from Dijkstra
  over the 4n² doors of its inner blocks, from three doors, as the way back is as long. Only the rooms that `T` contains
  on a level are measured. A loop goes over the levels, so nothing recurses.
- **The check:** four doors describe a block only if no other opening on its border leads to one more opening. The
  reference walks everything that can be reached from each such opening and refuses the input if it gets out again. Dead
  ends are fine. No union-find is needed, as such a walk stops at the first way out (as in Kotlin).
- **Best:** the same blocks, search and contract, about 4 times faster. All the ways through the inner blocks of a block
  are in one flat list with one entry per door. An entry holds only the ways that exist, and a way already includes the
  step to the next block, so the search meets half as many doors.

Cost of both: levels × rooms × three searches over 4n² doors, each with a heap.

## What Python brought

- **Integers are exact.** A corridor of 3⁶² − 1 steps just works. Go, Swift, Kotlin, Rust and Rattle refuse an answer
  beyond 64 bits, most of them also a detour on the way.
- **`int | None` for "no way"** instead of a magic number: mypy does not let an unknown distance be added. With integers
  of any size there is no largest one to use for infinity anyway.
- **`heapq`** saves the heap that Go, Swift, Kotlin and Ruby write by hand.
- **`dict.fromkeys("".join(…))`** lists the different names in the order of the text; a set would change its order with
  every run.
- **A `for` loop over a list that grows** is the whole queue of the naive version. For a list this is well defined.
- **`lazy from … import` (new in 3.15)** lets the best version take the parser from `day12.py`, which itself imports the
  best version. The name is only looked up at the first use, so neither module has to come first.
- **The generator `_ways`** serves both the check and Dijkstra, and reads well, but every door costs a resumed generator
  and a tuple. Part of what the flat list saves is that; it was not measured apart.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 432.52 ms | 400.95 ms |
| one | best | 97.75 ms | 95.27 ms |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included. Python 3.15, JIT off, Apple M4 Pro, versions in turns, three rounds,
load average 6.2 to 7.0 (other agents working), so **provisional**:

| Version | Time | Against the reference | First call |
|---|---|---|---|
| naive | refuses | | |
| **reference** | **214–225 ms** | | 213–236 ms |
| a queue in place of the heap, nothing else | 165–170 ms | 1.3× faster | 166–171 ms |
| **best:** flat lists, with `heapq` | **51–53 ms** | **4.2× faster** | 50–52 ms |
| flat lists and a queue | 31–33 ms | 6.8× faster | 31–32 ms |

**Best** is the third line. As in Kotlin, a queue alone brings little; most of the gain comes from the flat lists.

In a profile of the reference (cProfile, which slows down small calls) nearly all the time is in Dijkstra: its loop, the
generator and the heap.

## Rejected attempts

- **Only the queue** in the reference: not twice as fast, and no longer the shared algorithm.
- **Flat lists and a plain queue,** in which a door waits again when a shorter way to it turns up, was the first best
  version, 1.6 times faster than the heap on the real input. But its bound is worse (doors × ways between them), and the
  review built rooms that reach it, with short expensive ways beside long cheap ones: 26 s and 948 MB for 82 kB of input,
  where the reference took 0.9 s. With the heap best takes 0.5 s and 40 MB there.

Not tried: keeping the layout of a block from one level to the next, as the same doors are mostly connected on every
level; joining corridors and cutting dead ends before the search, as Swift's notes suggest. Both need more code and a
second kind of graph.

## Tests

`make test FILTER=day12`: the example with zero (40 steps, from the puzzle), one, two and eight expansions; the real
input without expansions; a workshop of one cell; a straight corridor, also beyond 64 bits; no way across; openings off
the middle, refused where they connect and fine as dead ends, as a round walk back to the same opening or in an unused
room; malformed and empty input; blank lines and `\r\n`; 500 seeded random schematics with many loops at zero to two
expansions, with a check that answers, `NoAnswer` and `Unsupported` all occur more than 100 times; the accepted answer.

Checked by breaking the code:

- no check of the openings, in either version: its own test and the random schematics fail;
- a step between blocks that costs two, or one search too few: the example and several other tests fail;
- the heap used as a stack: the random schematics and the real input fail;
- a round walk counted as a way through: at first no test failed, so it got its own.
