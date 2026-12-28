# Day 10: Icy Expanse (Swift)

Solution: [`Day10.swift`](../Sources/AdventOfCode/Day10/Day10.swift), best:
[`Day10Best.swift`](../Sources/AdventOfCode/Day10/Day10Best.swift) · tests:
[`Day10Tests.swift`](../Tests/AdventOfCodeTests/Day10Tests.swift) · other languages:
[Rust](../../rust/docs/day10.md), [Go](../../go/docs/day10.md),
[Kotlin](../../kotlin/docs/day10.md), [Python](../../python/docs/day10.md),
[Elixir](../../elixir/docs/day10.md), [Elm](../../elm/docs/day10.md),
[Ruby](../../ruby/docs/day10.md), [Rattle](../../rattle/docs/day10.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of regions separated by blank lines: grids of crystals (`#`, which block), paths
(`.`), robots (`@`, on a path) and shelters (`S`). An instruction moves a robot one tile up, down, left
or right, or does nothing when the way is blocked. All robots of a region must stand on shelters at the
same moment. In part one an instruction goes to one robot, in part two to all robots of the region.
The answer is the product of the fewest instructions per region.

**What is supported.** Part two has no efficient general solution. We rely on, and check, what holds
for the example and our input: crystals divide a region into *compartments* with one robot each.
Errors:

- two robots in one compartment, in both parts: `unsupported`. They could block each other, and the
  puzzle does not say how a broadcast resolves that;
- part two: joint positions that do not fit 64 bits, or more than 2²⁴ of them visited: `unsupported`;
- a robot without a shelter, robots that no broadcast shelters together, no region at all: `noAnswer`;
- any other character: `malformed`; a product beyond `Int`: `unsupported`.

A region without robots needs 0 instructions. Everything outside the rows counts as crystal, so a
region needs no border and its rows may differ in length.

## Solution

- **Naive** (both parts): breadth-first search over the positions of all robots together, on the
  grid itself. The parts differ only in where one instruction can lead. It refuses a region before the
  search when its compartment sizes (each counted as at least 2) multiply to more than 2¹⁷, so it refuses the real input; it is the
  oracle for the example and for small random regions. It shares the parser and the check of the
  compartments with the reference, but not the numbered tiles, tables or estimates.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A flood fill from
  every robot numbers its tiles and records where each move leads and the distance of the nearest shelter.
  - **Part one:** robots never meet, so the answer is the sum of those distances.
  - **Part two:** A\* over the joint positions, packed into one `UInt64`, with the fewest broadcasts
    per state in a `Dictionary`. The estimate is the largest of the exact distances of sub-problems:
    every robot alone, and every pair whose sizes multiply to at most 4,096, each from a backward
    search. No sub-problem needs more broadcasts than the whole region, and one broadcast lowers it by
    at most one, so the first goal taken from the queue is optimal. The queue is an array of stacks
    by broadcasts made + estimated.
- **Best, part two:** the same search with two changes. States of at most 22 bits keep their fewest
  broadcasts in a flat array (16 MB), and each robot's moves are stored already shifted into place, so
  a state is never unpacked into an array of tiles. Part one is far below a millisecond: best = reference.

A robot alone is the pair of that robot and an extra one-tile compartment that is always sheltered, so one
function builds all the tables (the idea is from the Rattle port). The extra robot takes 0 bits of the state.

## What Swift brought

- **Shifts are safe:** `<<` and `>>` by the full width or more give 0 instead of a trap or undefined
  behaviour, so the 0-bit field after 64 used bits needs no special case.
- **The default `Dictionary` is the main cost of the reference:** in a profile, lookup and hashing took the
  most samples there. A flat array alone made it 1.6× faster.
- **`Set<[Position]>` works at once** (arrays of `Hashable` are `Hashable`), but every state is a separate
  array on the heap. That is fine for an oracle.

## Measurements

One call, parsing included, `bench 10`. Swift 6.4, Apple M4 Pro, load average 10–17 (other agents
building), so **provisional**; three runs, the versions one after another in each:

| Version | Part one | Part two |
|---|---|---|
| naive | refuses the input | refuses the input |
| **reference** | **105–110 µs** | **26.6–26.7 ms** |
| best | = reference | **10.2–10.5 ms** |
| *example:* naive | 202 ms | 16.9 ms |
| *example:* reference | 13 µs | 0.15 ms |
| *example:* best | = reference | 0.43 ms |

On the example best is slower than the reference (not profiled). A made-up region that reaches the limit of 2²⁴ states was refused after 4.4 s with
a peak of 1.1 GB. The tests check the limit itself with a small one.

## Rejected attempts

- **Exact tables for groups of robots** (our first version, before reading the other notes): neighbouring
  robots in groups with a size product up to 5,000 and A\* with the largest group distance. It gave the
  accepted answer in 49 ms on its one cold run, against 28 ms for the first run of the reference.
- **Plain breadth-first search over packed states**, in a throwaway prototype: on the region with the most
  robots it passed 20 million states without an answer.
- **Only the flat array** in the reference: 16.3–16.9 ms, against 7.4–7.8 ms for a first best version with
  packed moves too.
- **That first best version**, with 32-bit distances, unchecked shifts and the flat array handled inside
  the search: about 3 ms faster than the current one, but harder to read. Unchecked shifts alone gained
  about 1 ms, narrower distances then nothing measurable.
- **A hand-written hash table** in best, for states of any width: 13.6–13.9 ms, slower than the flat array.

## Tests

`make test FILTER=Day10Tests`: the example and each of its regions; one robot; robots that move as one,
wait at a wall, leave a shelter and return, or can never be sheltered together; no shelter, no robots, empty
input; `\r\n`, repeated blank lines, ragged rows and no border; unknown characters; two robots in one
compartment; a product beyond `Int`; a state of exactly 64 bits and a wider one.

Random mazes: 150 inputs with up to five robots per region, and ten regions too large for a pair table, all
compared with the naive version (the tests also check that it did not refuse them); 30 regions of eight robots,
too many for the naive version, with the shelters where a random broadcast leads, so that an answer exists.

Checked by breaking the code: backward distances that grow by two, a state never improved after its first
visit (in the reference and in best), and swapped directions in the move table each failed several tests.
