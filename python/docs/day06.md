# Day 6: Obscured Airfield (Python)

Solution: [`aoc/day06.py`](../aoc/day06.py) · tests: [`tests/test_day06.py`](../tests/test_day06.py) · other
languages: [Rust](../../rust/docs/day06.md), [Go](../../go/docs/day06.md), [Swift](../../swift/docs/day06.md),
[Kotlin](../../kotlin/docs/day06.md), [Elixir](../../elixir/docs/day06.md), [Elm](../../elm/docs/day06.md),
[Ruby](../../ruby/docs/day06.md), [Rattle](../../rattle/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Lights form a square grid, each wired to its horizontal and vertical neighbours. An entry `ID-ID,ID,…` lists some wires
of one light; neither the order of the entries nor the IDs tell where a light is. Part one: the ID of the light in the
middle. Part two: turn, flip and shift the grid so that lights 1, 2 and 3 come to given points; the answer is where light
2026 then is, as `x,y`. Neighbours are one unit apart, so a scaled or tilted grid does not fit.

A wire counts once, however often and from whichever end it is listed. Every character up to the space separates entries,
as in Kotlin. IDs may have a plus sign or leading zeros: `+7`, `07` and `7` are the same light. Errors, in this order:

- an empty or blank input: `NoAnswer`;
- an entry that is not such a list, an empty item, a light wired to itself: `Malformed`;
- wires that are not exactly those of a square grid: `Malformed`;
- an even side in part one; in part two a missing light, or anchors that do not give the wanted light exactly one place:
  `NoAnswer`.

Anchors on one line fit two orientations. There is an answer only if both put the wanted light on the same point, that
is, if it lies on that line too.

## Solution

Both versions give each light its spot `(x, y)` in the untangled grid. They share the parser, the check of the grid,
`_middle` and `_locate`; tests with known answers check those.

- **Naive** (`_by_distances`): breadth-first distances from two corners on the same side. Their sum gives a light's row,
  their difference its column. O(lights + wires) too, but independent of any order of placing.
- **Reference** (`_row_by_row`): the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). The top row starts at
  a corner (two wires) and follows the edge (fewer than four) to the next corner. Below each light then comes its only
  neighbour without a place. O(lights + wires).
- **Best = reference:** a part takes about 2.6 ms, below the 10 ms from which the README allows a best version.

Neither layout asks whether its choices were forced or its distances make sense. `_untangle` checks the result instead:
one light on every spot of the square, 2 · side · (side − 1) wires, and each wire between neighbouring spots. A grid has
only that many neighbouring pairs, so no wire can then be missing or in a wrong place. The check is part of the timed call.

`_locate` tries the eight orientations, written out as a tuple of functions. One fits if all anchors need the same shift.
The places of the wanted light go into a set, and one element is the answer.

## What Python brought

- **Set operations say what the algorithm means:** `wiring[above] & unplaced` is "the neighbours without a place", and
  `spots.keys() >= {wanted, *anchors}` is "no light is missing".
- **`match word.split("-")` with `case [first, rest]`** refuses `7`, `7-8-9` and `7--8` in one pattern. It also excludes
  negative IDs, as `-7` splits in the wrong place.
- **`min(…, default=None)`** picks a candidate without depending on the order of a set, and says when there is none.
- **Complex numbers are a trap here.** They would make the turns shorter (Ruby does it that way), but Python's `complex`
  consists of two floats, so points would no longer be exact integers.
- **IDs of any length** just work, where Go, Swift, Kotlin and Rust limit them to 64 bits.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 5.09 ms | 5.08 ms |
| two | **reference** | 5.11 ms | 5.15 ms |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `make bench DAYS=6`, one run. Python 3.15, JIT off, Apple M4 Pro,
load average 5.7 to 6.5 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 3.13 ms | 3.09 ms | 3.4 ms |
| **reference** | **2.59 ms** | **2.59 ms** | 2.8–3.2 ms |

Steps and variants of part one, in turns with it, two rounds, load average 6.5 to 7.5 (the 3.28 ms and 1.01 ms are from
disturbed runs):

| Measured | Time |
|---|---|
| **the reference itself** | **2.56 and 3.28 ms** |
| only the parser | 0.92 and 1.01 ms |
| parser and layout, without the check of the grid | 1.53 and 1.57 ms |
| the reference with `split()` and `int()` | 2.39 and 2.42 ms |

By subtraction, in the quieter round: parsing about 0.9 ms, the layout 0.6 ms, and the check with the middle 1.0 ms. The
check costs the most, probably because it calls a function for every wire from both ends (not profiled).

## Rejected attempts

- **`split()` and `int()`** instead of `words` and `to_number` save about 7 %, and accept `1_000` and digits of other
  scripts.

Not tried: a flat array of neighbours or a hand-written parser, as in Rust's best variant. At this time the README does
not allow a best version.

## Tests

`make test FILTER=day06`: the example, and every light of it in part two; the puzzle's own anchors on a made-up grid, as
the example has no light 2026; even sides; empty input; missing lights; anchors on a line, on one point, too far apart,
scaled or tilted; repeated wires, blank lines, `\r\n`, signs and zeros; an ID of 5000 digits; malformed entries; a ring, a
torus, a star, two grids, a rectangle; in grids of side 2 to 4 every wire removed, every wrong one added, and every wire
replaced by every wrong one; 200 seeded random grids, turned, flipped and shifted, whose middle and places the generator
knows; 1500 random wirings on which the versions agree, also with random anchors, and which reach answers, `NoAnswer` and
`Malformed`; the accepted answers.

Checked by breaking the code:

- a top row that may leave the edge: the example, the random grids and the accepted answers fail, among others;
- no count of the wires, no check of the spots, or one good wire being enough: only the grids with one wrong wire and
  the random wirings fail;
- one orientation missing: the puzzle's anchors on the made-up grid and both random tests fail, but not the example or
  the accepted answers;
- any of several places taken as the answer: only the test of anchors on one line fails.
