# Day 10: Icy Expanse (Kotlin)

Solution: [`Day10.kt`](../src/commonMain/kotlin/aoc/day10/Day10.kt), best:
[`Day10Best.kt`](../src/commonMain/kotlin/aoc/day10/Day10Best.kt) · tests:
[`Day10Test.kt`](../src/commonTest/kotlin/aoc/day10/Day10Test.kt) · other languages:
[Rust](../../rust/docs/day10.md), [Go](../../go/docs/day10.md), [Swift](../../swift/docs/day10.md),
[Python](../../python/docs/day10.md), [Elixir](../../elixir/docs/day10.md),
[Elm](../../elm/docs/day10.md), [Ruby](../../ruby/docs/day10.md),
[Rattle](../../rattle/docs/day10.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Blank lines separate the regions, maps of crystals (`#`), paths (`.`), robots (`@`) and shelters (`S`). An
instruction moves a robot by one tile, or does nothing where a crystal is in the way. In part one it goes to one
robot, in part two to all robots of the region. The answer is the product, over the regions, of the fewest
instructions after which every robot is in a shelter.

**What is supported.** Crystals must divide a region into *compartments* with one robot each, as in our input. Errors:

- another character: malformed, wherever it is. Only blanks at the end of a line are ignored;
- no region, a robot that cannot reach a shelter, or robots that no broadcasts shelter at the same time: no answer;
- two robots in one compartment, in both parts: unsupported, as the puzzle does not say how a broadcast resolves it
  when they block each other;
- part two: a joint position of more than 64 bits, or more than 2²² joint positions stored for the whole input:
  unsupported. So is a product beyond `Long`, in both parts.

A region without robots needs 0 instructions. Everything outside the rows counts as crystal, so a region needs no
border and its rows may differ in length.

## Solution

- **Naive** (both parts): breadth-first search over the tiles of all robots together, on the map itself. The parts
  differ only in the function that lists where one instruction can lead. Before searching it adds up, over all
  regions, the ways to place the robots times their number, and refuses more than 500 000. So it refuses our input in
  both parts, and is the oracle for the example and random regions.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A flood fill from every robot
  numbers the tiles of its compartment and notes where every direction leads.
  - **Part one:** robots never meet, so it adds up their distances to the nearest shelter.
  - **Part two:** A\* over the joint positions, packed into one `Long`. The estimate is the largest of the exact
    answers for every robot alone and for every pair whose compartment sizes multiply to at most 4 096, from tables
    filled backwards from the shelters. The queue is a list of stacks by broadcasts made + estimated; the fewest
    broadcasts to each position are in a `HashMap`.
- **Best, part two:** the same search with an `IntArray` indexed by the position in place of the map, for regions
  that need at most 2²² entries, until the input has used up 2²⁴; the others keep the map. Part one takes far less
  than a millisecond: best = reference.

The naive version shares the parser, the flood fill and its checks with the reference, but not the tile numbers, tables
or estimates. A robot alone is a pair with `NOBODY`, a compartment of one tile that is a shelter (the idea is from the
Rattle port), so one class builds all the tables.

## What Kotlin and the JVM brought

- **`HashMap<Long, Int>` dominates**, about 70 % of the profile samples, and it boxes every key and value. The flat
  array makes the whole part 2.6 to 2.8 times faster.
- **Shifting by 64 is shifting by 0**, without a warning. `1L shl bits` is 1 for a position of 64 bits, so best
  checks the bits first; else it would choose an array of one entry.
- **Rows keep their own length.** `getOrNull(…) ?: CRYSTAL` does what padding would do, without the memory: one long
  row above many short ones would otherwise fill gigabytes.

## Measurements

One warm call, parsing included. Kotlin 2.5.0, JDK 25, Apple M4 Pro, load average 4.8 to 9.2 (other work running), so
**provisional**. Part two on the real input ran in turns, five rounds:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | refuses the input | refuses the input | |
| **reference** | **175–179 µs** | **37.7–41.0 ms** | 11 ms, 85–89 ms |
| best | = reference | **14.5–14.9 ms** | 62–64 ms |
| *example:* naive | 212 ms | 17.6 ms | 262 ms, 41 ms |
| *example:* reference | 14 µs | 0.15 ms | 6 ms, 13 ms |
| *example:* best | = reference | 0.26 ms | 15 ms |

Two of the five rounds of the reference did not become steady within 20 s. On the example best is slower, probably
as its arrays are far larger than the search needs (not profiled). A made-up region that reaches the limit of
positions was refused after about 1.5 s; a heap of 384 MB was enough for it, 256 MB was not.
Another one, eight robots in compartments of 16 × 16 tiles, needed between 384 and 512 MB.

## Rejected attempts

Variants of part two, against the reference and best:

- **A hand-written hash table** (open addressing in a `LongArray` and an `IntArray`): 22.5–25.0 ms in three of the
  rounds, one of them not steady. It is slower than the flat array and about four times the code.
- **Best without a limit on all its arrays together:** as fast on our input, but on 300 made-up regions of large
  compartments 169 ms against 42 ms for the reference; now 45 ms.
- **Spreading the bits of the key** before the `HashMap`: 37.2–38.3 ms, no clear gain.
- **Other limits for pair tables**, one run each. No pairs: 63 ms, best 36 ms. Up to 1 024: 43 and 15 ms. Up to
  65 536: 36 and 15 ms. Every pair: 54 and 54 ms, as the largest table costs more than the search it saves.

In a prototype, plain breadth-first search was stopped after three million positions in the region with the most
robots. A\* with the farthest robot as the estimate solved it; pairs cut the expanded positions almost forty times more.

## Tests

`make test FILTER=Day10Test`: the example and each of its regions; robots that move as one, wait at a wall, leave a
shelter and return, or can never be sheltered together; no shelter, no robots, no region; two robots in one
compartment; uneven rows; `\r\n` and blank lines; unknown characters; products and joint positions at and beyond 64
bits; both limits, set low, for one region and for many together; large compartments, too many for best's arrays.

Seeded random regions: 400 inputs of up to four robots per region and 20 regions with larger compartments, compared
with the naive version; 20 regions of eight robots, on which the reference and best agree. In half of the regions a
random walk of all robots places the shelters, so that an answer exists; the first and the last test check how many do.

Checked by breaking the code:

- table distances that grow by two: most tests fail, the random ones too;
- a position never improved after its first visit: the random regions and the accepted answers fail;
- a limit that counts every region on its own, in the naive version or the reference: only the test of the limits;
- no check of the 64 bits, or best without its check: only the test of 64-bit positions;
- a tile counted as its own origin where the way back is blocked: no test fails, as that only lowers some estimates.
