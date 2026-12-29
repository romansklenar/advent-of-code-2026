# Day 11: Sprawling Warehouse (Elm)

Solution: [`Day11.elm`](../src/Day11.elm) · tests: [`Day11Test.elm`](../tests/Day11Test.elm) · other languages:
[Rust](../../rust/docs/day11.md), [Go](../../go/docs/day11.md), [Swift](../../swift/docs/day11.md),
[Kotlin](../../kotlin/docs/day11.md), [Python](../../python/docs/day11.md), [Elixir](../../elixir/docs/day11.md),
[Ruby](../../ruby/docs/day11.md), [Rattle](../../rattle/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a machine with one register. Each line adds a constant to it (`acc = acc + X`) or subtracts
it from a constant (`acc = X - acc`), and may end with a strict condition (`if acc < Y` or `if acc > Y`); when that is
false, the line does nothing. There are no jumps, so every program ends. Part one: the register after the program,
started at 2026. Part two: how many integers, negative ones too, the program turns into 2026.

- An empty program changes nothing: 2026, and one location. No location at all is the answer 0, so there is no
  `NoAnswer`.
- `Malformed`: any other line, and a number beyond 2⁵³ − 1, whatever else is wrong with the input. Every number up to
  that is allowed, both ends too, as in Swift and Kotlin with their 64 bits (Go and Rust refuse the last two at each
  end). Blanks separate words, blank lines are skipped, a sign is fine (`acc + +5`).
- `Unsupported` in part one: a value beyond 2⁵³ − 1 on the way, even if a later line would lead back.
- `Unsupported` in part two: more locations within reach than the exact range can count, that is 2 · (2026 + Σ|X|) + 1
  beyond 2⁵³ − 1. This is Kotlin's rule. It refuses programs with huge constants even where the answer would be easy,
  but after this one check in front no value can leave the range. `Y` has no such limit.
- `Unsupported` in part two, very rarely: a sum of the reference beyond the range, see "No wrap-around" below. The naive
  version may still answer there.

## Solution

**Part one** runs the program. That is already the plain simulation, so there is no naive version.

**Part two.** A line changes the distance from 0 by at most |X|, so only locations within `reach` = 2026 + Σ|X| of 0 can
end at 2026.

- **Naive:** goes backwards from the set {2026}. Before a line there were the values it leaves alone and the shifted or
  mirrored ones at which it runs. The set is a list of disjoint ranges, sorted and joined after every line with a
  condition; the answer is its size. It solves the real input, but a condition can double the ranges, so it stops at two
  million of them, counted over all lines. It shares the parser and the check of `reach` with the reference.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). It follows *how many* locations
  lead to each value, not which. That number is a step function, kept as an unsorted list of changes: "from this value
  upwards, `by` more". At first every location within reach counts once. For each line:
  - a condition cuts the function in two. Each part must be 0 beyond the cut, so both get one more change there, with
    opposite signs;
  - where the line runs, an addition shifts the changes, and a mirror also turns a rise into a drop.

  The answer is the sum of the changes up to 2026. A condition adds at most two changes, so this is O(n²) for n lines,
  however scattered the locations are, and it needs no limit.
- **Best = reference:** both parts take less than a millisecond.

## What Elm brought

- **`case` on a list of words is the grammar.** `"acc" :: "=" :: minuend :: "-" :: "acc" :: condition` reads like the
  line itself, and whatever does not match is malformed. Swift has to compare the words by their index.
- **Custom types without a special case:** a line without a condition is `Always`, not a missing value.
- **2⁵³ is still exact**, one above the limit. So the cut above a condition's bound, `Y + 1`, needs no special case at
  the largest `Y`, where 64-bit integers would overflow.
- **No wrap-around.** The changes are not sorted, so their sum can leave the range on the way although the result fits.
  Kotlin lets it wrap around and gets the right result; here it would be rounded, so the sums use `Checked` and refuse.
  That takes about 2⁵¹ locations that lead to one value: of 600 made-up programs each with 40, 46 and 49 folds none was
  refused, with 51 folds 76 of 600, and no answer was wrong (compared with a copy of the algorithm in exact integers).

## Measurements

One warm call on the real input, parsing included, `scripts/aoc.js bench --one`, two or three runs each. Node 26.15.1,
Elm 0.19.3, Apple M4 Pro, load average 8 to 10 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | none | 64–78 ms, not steady within 20 s | 109 ms |
| **reference** | **89–91 µs** | **669–731 µs** | 1.4 ms, 3.6–3.8 ms |

Variants of part two, run in turns with the reference, two rounds:

| Variant | Time | Against the reference |
|---|---|---|
| parsing alone | 84–86 µs | about 13 % of it, and nearly all of part one |
| one loop that moves the changes and adds them up | 356–359 µs | 1.9× faster |
| **the reference itself** | **669 µs** | |
| changes at the same value joined in a `Dict` | 1.75–1.87 ms | 2.7× slower |

Made-up inputs of about 100 kB, one call each: at most 0.5 s for the reference, with 3 600 conditions that all cut
within reach; the naive version took no longer than about that, or refused.

## Rejected attempts

- **One loop** instead of `List.partition`, a sum and `List.map` goes through the list once and not three times. It
  needs a function with six arguments, and at this size the gain is not worth it.
- **Joining changes at the same value** keeps the list shorter, but the `Dict` costs more than it saves.
- **Going backwards as the reference** is about 100 times slower on the real input, as the locations break up into very
  many ranges. It stays as the naive version.

Not tried: a parser without lists of words.

## Tests

`make test FILTER=day11`: the example; the empty program; strict conditions; single lines with zero, one and two
locations; folds that double the locations, up to 2⁵¹, where the naive version may refuse; its limit; a sum out of
range; blanks, `\r\n` and signs; malformed lines, also behind an overflow; both ends of the range in part one; the
largest program part two accepts and the next one; conditions at both ends of the range; 150 seeded random programs on
which part two must count what part one finds by running every location that could matter; 1 000 with constants from
thousands to sums beyond the range, on which both versions agree; the accepted answers.

Checked by breaking the code:

- a mirror without its `+ 1`: the example, a single line, the folds, both random tests and the accepted answer fail;
- a `>` cut one too low: the example, two single lines, the programs compared with part one and the accepted answer
  fail, but not those with large constants, which hardly ever meet a bound exactly;
- `<` that accepts equality in part one: its own test and the comparison of the two parts fail;
- no room for the number of locations in the check of `reach`: only its three tests fail.
