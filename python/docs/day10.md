# Day 10: Icy Expanse (Python)

Solution: [`aoc/day10.py`](../aoc/day10.py), best: [`aoc/day10_best.py`](../aoc/day10_best.py) · tests:
[`tests/test_day10.py`](../tests/test_day10.py) · other languages: [Rust](../../rust/docs/day10.md),
[Go](../../go/docs/day10.md), [Swift](../../swift/docs/day10.md), [Kotlin](../../kotlin/docs/day10.md),
[Elixir](../../elixir/docs/day10.md), [Elm](../../elm/docs/day10.md), [Ruby](../../ruby/docs/day10.md),
[Rattle](../../rattle/docs/day10.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Blank lines separate the regions, maps of crystals (`#`), paths (`.`), robots (`@`) and shelters (`S`). An instruction
moves a robot by one tile, or does nothing where a crystal is in the way. In part one it goes to one robot, in part two
to all robots of the region. The answer is the product, over the regions, of the fewest instructions after which every
robot is in a shelter.

**What is supported.** Crystals must divide a region into *compartments* with one robot each, as in our input. The whole
input is checked first, in this order, and only then solved:

- another character, or a blank before or between tiles: `Malformed`. Blanks at the end of a line are ignored, as in
  Kotlin, and a line of nothing but blanks separates regions;
- two robots in one compartment, in both parts: `Unsupported`. They could block each other, and the puzzle does not say
  how a broadcast resolves that;
- no region, or a robot that cannot reach a shelter: `NoAnswer`.

Part two can also end with `NoAnswer`, when no broadcasts shelter all robots at once, or with `Unsupported`, when it
would store more than 2²¹ positions for the whole input, its tables included (in best also those of the halves). A region without robots needs 0
instructions. Everything outside the rows counts as crystal, so a region needs no border and its rows may differ in length.

## Solution

- **Naive** (both parts): breadth-first search over the tiles of all robots together, on the map itself. The parts
  differ only in the function that lists where one instruction can lead. Before searching it adds up, over the regions,
  the ways to place the robots, and refuses more than 2¹⁷. So it refuses our input in both parts, and is the oracle for
  the example and small random regions. It shares the parser, the flood fill and `Compartment.step` with the
  reference, but not the numbered tiles, tables or estimates.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A flood fill from every robot
  finds its compartment, with the nearest shelter first.
  - **Part one:** robots never meet, so it adds up their distances to the nearest shelter.
  - **Part two:** A\* over the joint positions, packed into one integer. The estimate is the largest of the exact answers
    for every robot alone and for every pair whose compartment sizes multiply to at most 4096, from tables filled
    backwards from the shelters. The queue holds stacks by broadcasts made + estimated; the fewest broadcasts to each
    position are in a dictionary. A robot alone is a pair with `NOBODY`, who is always sheltered (from the Rattle port).
- **Best, part two:** the same A\*, but over two halves of the robots. A half visits few positions compared with all
  robots together, so where its four broadcasts lead and what it still needs is computed once per position of the half
  and then looked up. A step of the search is then a few lookups and four `|`, however many robots there are. It has no
  tables for pairs across the halves; the estimate is a little weaker, but no less correct. Part one takes far less than
  10 ms: best = reference.

## What Python brought

- **No limit of 64 bits.** A joint position may have any number of bits, where Go, Swift, Kotlin, Rust and Rattle refuse
  more than 64; the product is exact too.
- **`dict.__missing__`** makes a half's positions a dictionary that fills itself, which is all the best version needs.
- **A dictionary of open tiles** needs no padding and no check of bounds.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 2.79 ms | 2.77 ms |
| two | **reference** | 870.32 ms | 872.64 ms |
| two | best | 302.69 ms | 318.63 ms |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call, parsing included, `bench --one`. Python 3.15, JIT off, Apple M4 Pro, load average 8 to 11 (other work
running), so **provisional**. Part two ran in turns, and most of its runs did not become steady within 20 s:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | refuses the input | refuses the input | |
| **reference** | **1.42 ms** | **424–474 ms** | 1.5 ms, 420–566 ms |
| best | = reference | **136–166 ms** | 137–156 ms |
| *example* (median of 7 calls): naive | 435 ms | 89 ms | |
| *example:* reference | 0.10 ms | 2.1 ms | |
| *example:* best | = reference | 1.8 ms | |

**The limit** bounds the memory. Made-up regions of 3 to 30 robots that reach 2²¹ positions were refused after 7 to 44 s
with a peak of at most 260 MB by the reference, and with 20 to 60 robots after 2.4 to 5.3 s with at most 293 MB by best.
Best counts five positions for each entry of a half; when it did not count them, 60 robots took more than 1.9 GB. The
pairs are counted before their tables are made, so 10 000 robots are refused at once. **The limit does not bound the
time:** every position costs an estimate over all pairs, and the reference had no result for 300 robots after 85 s, for
1000 robots after 300 s. Close to the limit one version may answer where the other refuses.

## Rejected attempts

Variants of part two, medians of five calls in turns in one process, load average 13 to 14, where the reference took
426 ms and best 144 ms:

| Variant | Time |
|---|---|
| best with a comparison written out in place of `max()` | 139 ms |
| the same with a flat array for positions of at most 22 bits | 113 ms |
| best without tables for pairs | 310 ms |
| reference without tables for pairs | 716 ms |
| reference, tables up to 1024, or for every pair | 434 ms |

- **The flat array** (a fifth faster) and tables up to 65 536 in the reference (388 ms) gain too little for what they add.
- **In prototypes:** tables for pairs across the halves in best left fewer positions but gained no time; breadth-first
  search, also from both ends at once, was stopped after millions of positions.

## Tests

`make test FILTER=day10`: the example and each of its regions; robots that move as one, wait at a crystal, leave a
shelter and return, or can never be sheltered together; no shelter, no robots, no region; rows of uneven length, `\r\n`
and blanks; malformed regions; two robots in one compartment; the order of the checks; joint positions and products
beyond 64 bits; both limits, that of part two set low for one region and for two together; 10 000 robots.

Seeded random mazes: 250 inputs of one or two regions with up to three robots, which reach answers and all three errors;
regions too large for the table of a pair, with an answer and without one; all compared with the naive version. 20
regions of seven robots, too many for the naive version, on which the reference and best agree.

Checked by breaking the code:

- table distances that grow by two: the example, the random regions and the accepted answers fail;
- a position never improved after its first visit, in the reference or in best: the random regions and the accepted
  answers fail, the example does not notice;
- a limit that counts every region on its own: only the test of the limit; no tables for pairs: nothing, as that only
  makes the search slower.
