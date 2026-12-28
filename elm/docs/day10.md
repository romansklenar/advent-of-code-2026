# Day 10: Icy Expanse (Elm)

Solution: [`Day10.elm`](../src/Day10.elm), best version: [`Day10/Best.elm`](../src/Day10/Best.elm) · tests:
[`Day10Test.elm`](../tests/Day10Test.elm) · other languages: [Rust](../../rust/docs/day10.md),
[Go](../../go/docs/day10.md), [Swift](../../swift/docs/day10.md), [Kotlin](../../kotlin/docs/day10.md),
[Python](../../python/docs/day10.md), [Elixir](../../elixir/docs/day10.md), [Ruby](../../ruby/docs/day10.md),
[Rattle](../../rattle/docs/day10.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Blank lines separate the regions, maps of crystals (`#`), paths (`.`), robots (`@`) and shelters (`S`). An instruction
moves a robot by one tile, or does nothing where a crystal is in the way. In part one it goes to one robot, in part two
to all robots of the region. The answer is the product, over the regions, of the fewest instructions after which every
robot is in a shelter.

**What is supported.** Crystals must divide a region into *compartments* with one robot each. Errors:

- another character, or a blank before or inside a row: `Malformed`, wherever it is. Blanks at the end of a row are
  ignored, as in Kotlin (Swift refuses them);
- no region, a robot that cannot reach a shelter, or robots that no broadcasts shelter together: `NoAnswer`;
- two robots in one compartment, in both parts: `Unsupported`, as the puzzle does not say how they block each other;
- a product beyond 2⁵³ − 1, in both parts: `Unsupported`;
- part two: a region whose robots can be placed in more than 2⁵³ − 1 ways, or more than 2¹⁹ states met in the
  whole input: `Unsupported`.

Apart from `Malformed`, the first region with an error decides, and within a region a shared compartment comes before a
missing shelter, as in Swift (Kotlin looks for shared compartments in all regions first). A region without robots needs
0 instructions. Everything outside the rows is crystal, so a region needs no border and its rows may differ in length.

This is Swift's and Kotlin's contract with smaller limits: they have 64 bits for a state, and 2²⁴ and 2²² states.

## Solution

- **Naive** (both parts): a breadth-first search over the positions of all robots together, on the map itself. The parts
  differ in the function that lists where one instruction can lead. It refuses an input before the search if the
  placements of the robots, times their number, add up to more than 500 000. So it refuses our input. It shares the
  parser, the flood fill and its checks with the reference.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md).
  - **Part one:** robots never meet, so it adds up the distances to the nearest shelters from one flood fill per robot.
  - **Part two:** A\* over the states, the tiles of all robots packed into one number whose bases are the sizes of the
    compartments. The estimate is the largest of the exact answers for every robot alone and for every two robots with
    at most 4 096 placements, from tables filled backwards from the shelters. The queue is a stack of states per
    estimated total. A robot alone is a pair with `nobody`, who is always sheltered (the idea is from the Rattle port).
- **Best, part two:** the same search and estimates. The next states come from adding a number per robot and direction,
  so a state is unpacked only to estimate it. For regions with up to 2²² placements the fewest broadcasts are in blocks
  of an `Array`, which all start as the same empty block, so that a tiny region does not pay for its size. Part one is
  under 10 ms: best = reference.

**The limit** counts, over all regions, the entries of the tables, before one is built, and the states that a search
meets, also those from which the robots can never be sheltered. The check for 2⁵³ comes even earlier and bounds the
robots to 52, so their pairs are few. It was set with made-up inputs of up to 100 kB: halls, mazes, tiny regions,
regions full of tables, many robots that can never all be sheltered. At 2²⁰ the worst of those tried first took 12 s, so
it was halved. At 2¹⁹ the worst of all takes 7.2 s and about 240 MB; the estimates for many robots make a state
expensive. A review found that states without a way to the shelters were not counted at first: an input of 43 kB then
took over 11 s.

## What Elm brought

- **`==` on a `Maybe` is slow.** `Array.get index table == Just Nothing` calls the generic comparison, which walks over
  the fields; it had 30 % of the samples in the first profile. A `case` does the same work with almost none.
- **`{ search | … }` copies the fields in a loop**, about 5 % of a later profile, so best uses the constructor instead.
- **No bit fields:** `Bitwise` and `//` keep 32 bits, so a state is unpacked with `modBy` and `Checked.floorDiv`.
- **A record type can be open:** `Day10.Best` must not import `Day10`, which imports it. It takes any record with the
  three fields it needs, and the estimate as a function.

## Measurements

One warm call, parsing included, `scripts/aoc.js bench --one`, in turns. Node 26.15.1, Elm 0.19.3, Apple M4 Pro, load
average 7.4 to 9.0 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | refuses the input | refuses the input | |
| **reference** | **3.2 ms** | **391–400 ms** | 8–9 ms, 437–455 ms |
| best | = reference | **180–191 ms** | 205–209 ms |
| *example:* naive | 1.59 s | 139 ms | 1.75 s, 159 ms |
| *example:* reference | 0.18 ms | 4.7 ms | 2.6 ms, 15 ms |
| *example:* best | = reference | 4.5 ms | 14 ms |

Best is 2.1 to 2.2 times as fast, so it only just earns its place; two of its three runs were not steady within 20 s.
The rows of the example are from slightly older code. In a profile of the reference about 29 % of the time was in
`Dict.get` and 12 % in `Dict.insert`, inclusive. elm-optimize-level-2, one run each with older code: 346 ms for the
reference, 177 ms for best, 2.4 ms in part one.

## Rejected attempts

Variants of the reference for part two, which took 482 to 605 ms at that time (load about 10, most runs not steady):

- **Only an `Array` for the fewest broadcasts:** 383–455 ms.
- **The same with a hand-written loop that packs a state:** 365–401 ms.
- **A `Dict` of blocks of 32 states:** 722 ms, one run.
- **Other limits for the tables,** three single calls each, against 433–483 ms: no pairs 703–755 ms; up to 1 024
  placements 438–590 ms; up to 65 536 placements 431–759 ms; every pair 2.2–3.7 s.

## Tests

`make test FILTER=day10`: the example and its regions; every direction, robots that move as one, wait at a crystal,
leave a shelter and return, or can never be sheltered together, also three of which any two can; no region, no robots,
no shelter, shared compartments; blanks, uneven rows, unknown characters; products and states at and beyond 2⁵³; the
limit, set low and as it is, for one region and for many; long corridors, with and without arrays in best; 300 random
inputs per part, compared with the naive version, and 60 regions of eight robots, on which the reference and best agree;
the accepted answers.

Checked by breaking the code:

- a state never improved after its first visit, in the reference: the random regions and the accepted answer fail;
- the moves up lead down: the example, the test of the directions and the accepted answers fail;
- a limit for every region on its own: only the two tests of the limit for the whole input fail;
- no check of the exact range of a state: only the test of 53 bits fails;
- a wrong place in best's blocks: the random regions and the accepted answer fail;
- table distances that grow by two: the search does not end, as an estimate that falls too fast leaves states behind in
  the queue. The harness stops the tests after two minutes.
