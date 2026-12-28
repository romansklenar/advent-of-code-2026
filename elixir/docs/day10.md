# Day 10: Icy Expanse (Elixir)

Solution: [`day10.ex`](../lib/aoc/day10.ex), best: [`best.ex`](../lib/aoc/day10/best.ex) · tests:
[`day10_test.exs`](../test/aoc/day10_test.exs) · other languages: [Rust](../../rust/docs/day10.md),
[Go](../../go/docs/day10.md), [Swift](../../swift/docs/day10.md), [Kotlin](../../kotlin/docs/day10.md),
[Python](../../python/docs/day10.md), [Elm](../../elm/docs/day10.md), [Ruby](../../ruby/docs/day10.md),
[Rattle](../../rattle/docs/day10.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Blank lines separate the regions, maps of crystals (`#`), paths (`.`), robots (`@`) and shelters (`S`). An instruction
moves a robot by one tile, or does nothing where a crystal is in the way. In part one it goes to one robot, in part
two to all robots of the region. The answer is the product, over the regions, of the fewest instructions after which
every robot is in a shelter.

**What is supported.** Crystals must divide a region into *compartments* with one robot each. Errors:

- two robots in one compartment, in both parts: `:unsupported`. They could block each other, and the puzzle does not
  say how a broadcast resolves that;
- part two: more than 2²³ units of work for the **whole input**: `:unsupported`. A queued position counts once per table
  that its estimate reads, at least one per robot, and an entry of a table for two robots counts once. Regions of more
  than 2 896 robots are refused at once;
- no region, a robot without a shelter, robots that no broadcasts shelter at the same time: `:no_answer`;
- another character: `:malformed`, wherever it is.

A region without robots needs 0 instructions. As in Kotlin, blanks at the end of a line are ignored, and a line of
only blanks separates regions; blanks elsewhere are malformed. What lies outside the rows counts as crystal, so a
region needs no border and its rows may differ in length.

**Difference from the other ports:** integers are exact, as in Ruby. Neither a large product nor a joint position
beyond 64 bits is an error; only that limit ends a search.

## Solution

- **Naive** (both parts): breadth-first search over the tiles of all robots together, on the map itself. The parts
  differ only in where one instruction can lead. Before searching it adds up, over all regions, the ways to place the
  robots times their number, and refuses more than 500 000. So it refuses our input in both parts. It shares the
  parser and the check of the compartments with the reference, but no numbered tiles, tables or estimates.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A flood fill from every robot
  finds its compartment and the nearest shelter.
  - **Part one:** the sum of those distances, as robots never meet.
  - **Part two:** A\* over the joint positions, packed into one integer. The estimate is the largest of the exact
    answers for every robot alone and for every pair whose compartment sizes multiply to at most 4 096, from tables
    filled backwards from the shelters. No part of the group needs more broadcasts than the whole, and one broadcast
    lowers an answer by at most one, so the first finished position taken from the queue is optimal. The queue is a
    map from broadcasts made + estimated to a list, used as a stack.
- **Best, part two:** the same search with three changes, for regions without any pair table and at most 2²¹ joint
  positions: the fewest broadcasts to each position are in an `:atomics` array, each move is stored with what it adds
  to the position and the estimate, and a queue entry is one integer. The other regions get the reference's search.

## What Elixir and the BEAM brought

- **Atoms sort after numbers**, so `:never` is infinity: `max/2` keeps it, and `count < Map.get(made, position,
  :never)` is true for a new position.
- **Mixed radix, not bit fields.** Integers from about 60 bits on live on the heap. Multiplying by the exact size of
  each compartment keeps a position smaller than whole bits per robot do.
- **Garbage collection is a large part of the time.** With a heap that is large from the start, the reference took 100
  instead of 125 ms and best 42 instead of 65 ms. We do not set this in the solution, as it would need a process of
  its own.
- **`:atomics` is a mutable array** outside the heap, so a collection never copies it.

## Measurements

One warm call, parsing included. Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average 8 to 14 (other work running),
so **provisional**. The versions ran in turns:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | refuses the input | refuses the input | |
| **reference** | **2.2–2.7 ms** | **124–158 ms** | 7–10 ms, 129–162 ms |
| best | = reference | **65–66 ms** | 70–71 ms |
| *example:* naive | 392 ms | 63 ms | 385 ms, 65 ms |
| *example:* reference | 0.14 ms | 2.2 ms | 5 ms, 7 ms |
| *example:* best | = reference | 2.2 ms | 7 ms |

Three of the five runs of the reference's part two did not become steady within 20 s. In a profile of the reference
(`:tprof`, without garbage collection) no function stands out: moving the robots, packing positions and the lookups in
maps share most of the time.

**The limit.** Two robots allow the most positions: a made-up region that can never be solved was refused after 6.4 to
6.7 s with a peak of 1.1 GB. Three and eight robots took 1.3 to 3.4 s and 0.5 to 0.8 GB. Before a position counted by
tables, 400 robots with a table for nearly every pair were refused only after 18 s; now it takes 0.6 s.

**Best's array** is not counted against the limit. For 500 made-up regions with large compartments but hardly any
search, best took 2.8 to 2.9 s against 2.4 s for the reference, with the same peak memory.

## Rejected attempts

- **Only the array** in best: 66 ms against 92 ms for the region with the largest compartments, 1.4×.
- **The array and the weighted moves, with tuples in the queue:** 88 to 92 ms for the whole part, 1.4 to 1.7×. Entries
  of one integer made it 65 ms, as they leave less to collect.
- **One flood fill for both parts** that also numbers the tiles and lists all moves: part one took 8.7 ms, though on a
  busier machine, against 2.4 ms.

## Tests

`make test FILTER=day10`: the example and each of its regions; robots that move as one, wait at a crystal, leave a
shelter and return, or can never be sheltered together; several shelters, none, no robots, no region; two robots in
one compartment; malformed characters; blanks, `\r\n`, uneven rows; an answer and positions beyond 64 bits; all
limits, set low, for one region and for many together. Seeded random mazes: 300 inputs of up to three robots per
region and 20 regions too large for a pair table, compared with the naive version; 15 regions of eight robots, on
which the reference and best agree. In about three quarters of the regions a random walk of all robots places the
shelters, so that an answer exists.

Checked by breaking the code:

- a position never improved after its first visit, in either version: random regions and the accepted answers fail;
- a limit for every region on its own, or another price of a position: only a test of the limits fails;
- a tile not counted as its own origin where the way is blocked: the example and most random tests fail;
- a compartment may hold two robots: only the test for that fails;
- table distances that grow by two: the tests ran into a time limit of 25 s; probably the search never ends.
