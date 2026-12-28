# Day 6: Obscured Airfield (Elixir)

Solution: [`day06.ex`](../lib/aoc/day06.ex) · tests: [`day06_test.exs`](../test/aoc/day06_test.exs) · other languages:
[Rust](../../rust/docs/day06.md), [Go](../../go/docs/day06.md), [Swift](../../swift/docs/day06.md),
[Kotlin](../../kotlin/docs/day06.md), [Python](../../python/docs/day06.md), [Elm](../../elm/docs/day06.md),
[Ruby](../../ruby/docs/day06.md), [Rattle](../../rattle/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Lights form a square grid, each wired to its horizontal and vertical neighbours. A line `ID-ID,ID,…` lists some wires
of one light; neither the order nor the IDs tell where a light is. Part one: the ID of the light in the middle. Part
two: turn, flip and shift the grid so that lights 1, 2 and 3 come to given points; the answer is the point `x,y` of
light 2026. Neighbours are one unit apart, so a scaled or tilted grid does not fit.

A wire counts once, however often and from whichever end it is listed. Every byte up to the space separates lines.
Errors:

- no wires at all: `:no_answer`;
- a line that is not such a list, or a light wired to itself: `:malformed`;
- wires that are not exactly those of a square grid: `:malformed`;
- an even side in part one; in part two a missing light, or anchors that do not give the wanted light exactly one
  place: `:no_answer`.

Anchors on one line fit two orientations. There is still an answer if both agree, so for a light on that line.

**Where the ports differ** we side with Swift and Kotlin: an ID may have a sign (`+7`; Go and Rust refuse it), and
anchors that leave a choice are `:no_answer` (Rattle: unsupported). A dash always separates, so there are no negative
IDs. IDs and coordinates are exact, of any size, as in Ruby.

## Solution

Every layout returns the grid as rows of IDs, in any orientation. `middle/1` and `locate/3` are shared, so tests with
known answers check those two.

- **Reference** (`lay_out`): the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). The top row starts at
  the corner with the smallest ID (two wires) and follows the edge (three wires) to the next corner. Below each light
  comes its only neighbour without a place.
- **Naive** (`lay_out_naive`): breadth-first distances from two corners on the same side. Their sum gives a light's
  row, their difference its column. It has a check of its own: the places fill the square, the number of wires is
  right, and each wire joins adjacent places.
- **Best = reference:** a variant twice as fast was rejected for its length (below).

The reference takes the first neighbour that will do. Its check makes up for that: as many rows as columns, all lights
in a row wired, 2 · side · (side − 1) wires in total. Each light is already wired to the one above it, and none is
placed twice. So all wires of a grid are there, and the total leaves room for no other. `locate/3` then tries the eight
orientations; one fits if all anchors need the same shift.

## What Elixir and the BEAM brought

- **The number of wires is a pattern:** `[_, _]` is a corner, `[_, _, _]` an edge. Matching also stops early, while
  `length/1` would count every wire of a light that has thousands.
- **A filter in a `for`:** `[shift] <- [shifts(…)]` keeps only the orientations that need exactly one shift.

## Measurements

One warm call on the real input, parsing included, each version in its own virtual machine. Elixir 1.20, Erlang/OTP 29,
Apple M4 Pro, load average 6 to 8 (other agents working), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 3.90–3.92 ms | 4.15–4.22 ms | 7.1–8.5 ms |
| **reference** | **2.67–2.81 ms** | **2.72–2.93 ms** | 6.0–7.7 ms |

By steps, medians of 200 calls in one machine, where everything was slower than above: reading the distinct wires takes
about a third of part one, listing the neighbours a quarter, the layout and its check the rest.

## Rejected attempts

- **A faster variant of the shared algorithm:** 1.43–1.51 ms for either part, about 1.9× faster, measured in turns with
  the reference. It read the numbers straight from the bytes into the lists of neighbours, without a list of wires, and
  kept no set of placed lights: what remains of a light's neighbours without those above, left and right is the one
  below. Each of the two changes alone gave 1.3 to 1.5×. We dropped it, as 1.3 ms are not worth 148 more lines.
- **Adding up an ID digit by digit** in that variant was about 10 % faster than `String.to_integer/1`, but an ID of
  200 000 digits took 2.1 s instead of 11 ms.
- **The reference without `Enum.uniq/1`,** looking for a repeated wire in the list of neighbours instead: 1.76–1.78 ms
  up to the neighbours instead of 2.24–2.25 ms in the same run. It is slow for a light with thousands of wires.
- **Not tried:** the walk along the diagonal of Rust's and Ruby's best variants, which does not check the whole grid.

## Tests

`make test FILTER=day06`: the example, and every light of it in part two; the puzzle's own anchors on made-up grids; 150
seeded random grids, turned, flipped and shifted, whose middle and points the generator knows; anchors on a line, alone,
scaled, tilted, on one point or missing; huge IDs and coordinates; repeated wires, signs, blanks; malformed lines; in
grids of side 2 to 4 every wire removed, every wrong one added, and every wire replaced by every wrong one; lines, a
comb, rings, stars, rectangles, a cylinder, a torus, a Möbius strip, two components; 1 200 random wirings and 10 000
random texts on which all versions agree; the accepted answers.

Checked by breaking the code:

- a top row that may leave the edge, no check of the rows, no count of the wires, or one orientation missing: at least
  two tests fail each time;
- taking the first orientation that fits: only the test of anchors on a line fails;
- no count of the lights in the naive version: only the comb fails, by its memory.
