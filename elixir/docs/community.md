# Our Elixir solutions compared with community solutions

On 2026-12-28 we compared our Elixir port with six public Elixir repositories for AoC 2026 on GitHub. We only read
their code, pinned to one commit each, and never built or ran it. So everything about other people's code comes from
reading, and "wrong when …" means that we found the case in the code, not that we saw it fail. The only timings are of
our own code and of our own prototypes.

| Repository (pinned) | Days | Lines¹ | Tests for 2026 | Beyond Elixir and OTP | Licence |
|---|---|---|---|---|---|
| [royveshovda/aoc][roy] | 1–12 | 1,480 | examples, answers | own grid and search helpers | MIT |
| [Splagoon/AdventOfCode2026][spl] | 1–12 | 1,509 | none | Z3 through `zee3`, `priority_queue` | CC0-1.0 |
| [lud/adventofcode][lud] | 1–12² | 1,675 | examples, answers | own `aoc` package and grid, Z3 | none found |
| [kristoffn/aoc-2026][kri] | 1–10, 12 | 1,417 | none | – | GPL-3.0 |
| [bjorng/advent-of-code][bjo] | 1–9, 11 | 1,640 | examples, answers | – | Apache-2.0 |
| [sevenseacat/advent_of_code][sev] | 1–11² | 925 | examples, answers | own helpers, `libgraph` | none found |

¹ The day files, without shared helpers. Ours: 2,625 lines, with the naive and the best versions.
² Parts are missing: lud's day 9 part two is unfinished by its own note; sevenseacat has no part two on days 7, 9 and
11, and notes that the one of day 10 is too slow.

The puzzles are those of 2026. As we ran nothing, we cannot say that every answer is right. Elixir repositories that
reach day 12 are rare: among about thirty whose file lists we looked at, we saw only one more, with half of the days.

## Summary

- **One idea made our code clearly faster:** lud's day 12 keeps only the doors through which a room is entered. Our
  reference takes about half its time since we do the same, and is not longer.
- **What they do better:**
  - *Ranges as values* (lud, bjorng): `first..last//1` with `Range.size/1` and `Range.shift/2` on day 11, where we have
    tuples and a helper.
  - *Generality:* kristoffn solves day 10 with several robots in one compartment, royveshovda day 12 with openings
    anywhere on a side. We refuse both as `:unsupported`.
  - *OTP's new `:graph` module* (bjorng): shortest ways without a search of one's own on day 6.
- **What we do better:**
  - *Errors:* ours are values of three kinds. Theirs raise, print `nil`, skip what they do not know, or answer anyway.
  - *Assumptions:* we check the grid (day 6), uniqueness (days 7 and 9) and side entrances (day 12), or refuse.
  - *Tests:* we found no second solution compared on random inputs in any of them.
- **The language helps everyone:** integers are exact, so nobody has the overflows of the other languages. Floats are
  the exception, on day 7 (sevenseacat) and day 8 (sevenseacat, kristoffn).

## Per day

- **Day 1:** the same count everywhere, then a full sort. Equal counts follow the order of the map, so the answer can
  depend on it; royveshovda raises on a tie for the third place. Ours has a fixed rule.
- **Day 2:** nobody has our closed form. Four take one move at a time from six counts, bjorng from the list itself, so
  in quadratic time. sevenseacat uses up a whole colour per step, the shortest way to see why the closed form holds.
  Splagoon skips unknown letters silently.
- **Day 3:** pairs of trees and a `MapSet` (lud, royveshovda, kristoffn, bjorng), or every square from each tree
  (Splagoon, up to a size fixed in the code; sevenseacat, square maps only). bjorng takes one side per square like us;
  royveshovda and kristoffn divide by the number of finds, lud removes duplicates. Ours looks only at sides that fit.
- **Day 4:** ours follows one instruction at a time, theirs mostly go through the barcode from left to right until two
  colours differ. lud and bjorng lay its pieces over each other as lists, close to our naive version. lud tries only a
  few instructions in part one.
- **Day 5:** lud, royveshovda and kristoffn search breadth-first like us, bjorng depth-first; in part one Splagoon and
  sevenseacat go through all sequences of buttons. Splagoon presses *exactly* three times, right only if some button
  leaves 0 alone. Splagoon, lud, kristoffn and sevenseacat apply part two's display limit to part one, which matters
  only for larger numbers on the buttons. Several digits to append: lud raises, Splagoon skips the button, bjorng
  appends them wrongly.
- **Day 6:** distances from corners (royveshovda, kristoffn) as in our naive version; row by row (lud, bjorng) or along
  the diagonals (sevenseacat). Splagoon needs no layout, but takes the first point at the right distances from the
  anchors, and several can have them. kristoffn finds the middle with a search from every light. No one checks all
  wires.
- **Day 7:** royveshovda and kristoffn eliminate like our naive version, but with fractions; kristoffn only counts
  contradictions. bjorng stays in whole numbers and takes only the equations connected with the target, so it misses
  contradictions elsewhere. lud and Splagoon ask Z3, but not whether the answer is unique. Part one of royveshovda
  follows one statement per name and never ends on a circle.
- **Day 8:** the same tracing. royveshovda takes an exact integer root, kristoffn corrects a float, sevenseacat does
  not. Splagoon stores millions of steps up to a fixed one, lud all it needs, and bjorng walks through them.
- **Day 9:** royveshovda has our paths with two ends, on a map of edges instead of tiles. It, kristoffn and Splagoon
  stop at the first circuit. bjorng tries each shape one step ahead and raises if tiles stay open. By reading,
  kristoffn's part one hands the board, not its print time, to `IO.puts/1`, which would raise.
- **Day 10:** A\* with single robots as the estimate, weaker than our pairs; Splagoon even takes the distance without
  walls. Splagoon pairs robots and shelters in reading order, lud takes the nearest shelter as the only goal. With two
  robots in a compartment, only kristoffn lets them block each other, and matches robots with shelters.
- **Day 11:** backwards with ranges like our naive version (lud, bjorng, Splagoon); lud raises where the answer is 0,
  as no range is left. royveshovda goes forwards like us, with counted ranges in a fixed window.
- **Day 12:** the same steps between doors, level by level. lud assumes four doors per room, without a check. kristoffn
  takes the first opening on each side of a mundane room, wrong if it has several. Splagoon follows every way without
  remembering where it was, so a loop in a maze would never end. royveshovda keeps every opening that leads to another,
  at every level.

## Ideas tried and worth a thought

Measured in turns with the old code, two rounds or more, Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average 6 to 12
(other agents working), so **provisional**. Tests and accepted answers of the day pass with either change.

1. **Adopted: day 12, only the doors of entry** (lud). In `exits/3`, crossing a room and stepping into the next one is
   one move, so the priority queue sees about half the doors. The reference takes 119–138 ms (one run of four not
   steady) instead of 228–253 ms, with one line less. It is still Dijkstra with the same check. Best stays, as it is
   1.5× faster still.
2. **Not adopted: day 11, ranges in the naive version** (lud, bjorng). An empty range is a value, so the helper
   `range/2` goes away: three lines less, and `Range.size/1` says what it counts. It takes 65 ms instead of 40 ms, which
   does not matter for an oracle. A matter of taste.

## Ideas rejected

- **Day 12, a door waits again only for a shorter way** (kristoffn): 205–239 ms against 228–233 ms alone, within the
  noise, and nothing on top of idea 1 (125–138 ms). Our mazes have few loops.
- **Day 6, `:graph` for the naive layout** (after bjorng): nine lines less, as each row is the shortest way between its
  two ends, but 31–33 ms instead of 4 ms. Adding the wires of one light is quadratic there: a star of thousands took so
  long that a test timed out, until we checked the corners first. It also ties the port to OTP 29.
- **Day 10, single robots as the estimate** (lud, royveshovda): 219–241 ms (one run not steady) instead of 126–128 ms.
  **Robots that share a compartment** (kristoffn): more general, but all ports refuse them.
- **Day 12, openings anywhere** (royveshovda): more general, but their number can grow with every level, and all ports
  refuse such rooms.
- **Day 2, six counts in the naive version** (four of six): it would be linear and need no limit, but ours follows the
  puzzle word by word, which is what an oracle is for. Not measured.
- **Day 9, a map of edges** (royveshovda): one entry per side instead of two, but a tile must then look up four of
  them. Not tried, as it looked no shorter.
- **Day 8, an integer root** (royveshovda): would save microseconds. **Day 7, Z3:** a native program for a few dozen
  lines. **Only the connected equations** (bjorng): a contradiction elsewhere would go unnoticed.
- **Day 1, sorting all counts** (all) and **day 5, digits as a list** (lud, sevenseacat): measured before, see
  [`day01.md`](day01.md) and [`day05.md`](day05.md).

[roy]: https://github.com/royveshovda/aoc/tree/8d7564d2657d7803bf642757f470308db1982476/lib/2026
[spl]: https://github.com/Splagoon/AdventOfCode2026/tree/7358d57b381b399b9012c1e7cefdc4cd913c2acb
[lud]: https://github.com/lud/adventofcode/tree/38e68d1da07e6c0882fcecdad8f46a0f048b4a50/lib/solutions/2026
[kri]: https://github.com/kristoffn/aoc-2026/tree/ea11b7cedcf9125813ee9b88e58faf7d544b7a09
[bjo]: https://github.com/bjorng/advent-of-code/tree/4b7134f1f8c2e667915d8fee4ee37159071c06f1/2026
[sev]: https://github.com/sevenseacat/advent_of_code/tree/e45a65437d18f397f8fd7baf3dc41fb7e9e1a047/lib/y2026
