# Day 11: Sprawling Warehouse (Kotlin)

Solution: [`Day11.kt`](../src/commonMain/kotlin/aoc/day11/Day11.kt) · tests:
[`Day11Test.kt`](../src/commonTest/kotlin/aoc/day11/Day11Test.kt) · other languages:
[Rust](../../rust/docs/day11.md), [Go](../../go/docs/day11.md), [Swift](../../swift/docs/day11.md),
[Python](../../python/docs/day11.md), [Elixir](../../elixir/docs/day11.md),
[Elm](../../elm/docs/day11.md), [Ruby](../../ruby/docs/day11.md),
[Rattle](../../rattle/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a machine with one register. Each line adds a constant to it (`acc = acc + X`) or subtracts
it from a constant (`acc = X - acc`), and may end with a strict condition (`if acc < Y` or `if acc > Y`); when
that is false, the line does nothing. Part one: the register after the program, started at 2026. Part two: how many
integers, negative ones too, the program turns into 2026.

- An empty program is the identity: 2026, and one start.
- No start at all is an answer, 0, so this day has no "no answer".
- Malformed: any other line, and a number that does not fit a `Long`. All of `Long` is allowed, both ends too, and so
  is a plus sign (`acc + +5`), because `toNumber()` reads numbers that way everywhere in this port. Spaces and tabs
  separate words, blank lines are skipped.
- Unsupported in part one: a value beyond `Long` on the way, even if a later line would lead back.
- Unsupported in part two: more starts within reach than a `Long` can count, that is 2 · (2026 + Σ|X|) + 1 beyond
  `Long`. So programs with huge constants are refused even where the answer would be easy. `Y` has no such limit.

## Solution

**Part one** runs the program. That is already the plain simulation, so there is no naive twin.

**Part two.** A line changes the distance from 0 by at most |X|, so only starts within `reach` = 2026 + Σ|X| of 0 can
end at 2026. The check of `reach` comes first, for both versions; after it every value and every number of starts fits.

- **Naive:** goes backwards from the set {2026}. Before a line there were the values it leaves alone and the shifted or
  mirrored ones at which it runs. The set is a list of disjoint `LongRange`s, sorted and joined after every line with a
  condition; the answer is its size. It solves the real input, but every condition can double the ranges, so it
  refuses to go on with more than 200 000. It shares the parser and the check of `reach` with the reference.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). It follows *how many* starts reach
  each value, not which. That number is a step function, kept as an unsorted list of changes: "from this value
  upwards, `by` more". At first every start within reach counts once. For each line:
  - a condition cuts the function in two. Each part must be 0 beyond the cut, so its changes must add up to 0; one
    more change at the cut makes up what is missing, with opposite signs in the two parts;
  - where the line runs, an addition shifts the changes, and a mirror also turns a rise into a drop.

  The answer is the sum of the changes at or below 2026. A condition adds at most two changes, so this is O(n²) for n
  lines, however scattered the starts are.
- **Best = reference:** both parts take far less than a millisecond.

## What Kotlin and the JVM brought

- **A condition is two `LongRange`s**, where the line runs and where it rests. `in` asks it, the naive version
  intersects with it, and the cut is where the upper one begins. Neither version has to tell `<` from `>`.
- **Ranges include their end**, so one can reach `Long.MAX_VALUE`. `Long.MIN_VALUE..<y` is empty for the smallest `y`,
  as it should be, but `y + 1..Long.MAX_VALUE` would wrap around for the largest and hold everything: a special case.
- **Silent wrap-around is useful once.** The changes are not sorted, so their sum may leave `Long` on the way, while the
  result is a number of starts and fits. `sumOf` gives the right result; checked additions could refuse for nothing.
- **`partition` with destructuring and `fold`** make each line a step from one list to the next, without mutable state.
  That costs time (below).
- **Destructuring a list of words** (`val (target, equals, left, operator, right) = words`) names the places of the
  grammar. It throws on a shorter list, so the number of words is checked first.

## Measurements

One warm call on the real input, parsing included, `make bench DAYS=11`, two runs. Apple M4 Pro, JDK 25, load average
about 5 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | none | 4.3–4.4 ms | 28–29 ms |
| **reference** | **37 µs** | **119–121 µs** | 5–6 ms, 8 ms |

A variant of part two in turns with the reference, three rounds, load average 5.5 to 5.8:

| Variant | Time | Against the reference |
|---|---|---|
| **the reference itself** | **120–124 µs** | |
| changes moved in place, in one loop | 49–51 µs | 2.4× faster |

Part one spends nearly all its time on parsing, as a line is then one addition or subtraction (a guess from the
code, not profiled). Part two has the same parsing in it.

## Rejected attempts

- **Moving the changes in place:** one list of mutable objects, and a loop that moves each and adds up the
  surplus at once. The gain is about 70 µs, most likely from the lists and objects it does not allocate (not profiled).
  Under a millisecond the reference stays with immutable values and this port adds no best version.
- **Going backwards as the reference** is some 36 times slower on the real input, as the starts break up into very many
  ranges. It stays as the naive version.

- **A condition that always holds** instead of `null` for a line without one (an idea from a public solution, see
  [`community.md`](community.md)) removes three special cases, but part two takes 216 instead of 121 to 138 µs, as every
  such line is then cut in two for nothing.

Not tried: joining changes at the same value, and a parser without lists of words.

## Tests

`make test FILTER=Day11Test`: the example; the empty program; strict conditions; single lines with zero, one and two
starts; folds that double the starts up to 2²⁰, where the naive version may refuse; spacing, `\r\n` and signs;
malformed lines, also behind an overflow; both ends of `Long` in part one; the largest program part two accepts and the
next one; conditions at the ends of `Long`; 300 seeded random programs near ±2026 against running part one from every
start that could matter (0 to 3 starts all occur); 1 000 with constants from thousands to sums beyond `Long`, on
which both versions agree; the accepted answers.

Checked by breaking the code:

- a mirror without its `- 1`, or a cut one too low: the example, the random programs and others fail;
- `<` that accepts equality, in every version: the example and the fixed cases fail, but not the random programs, as all
  versions are wrong together;
- `y + 1` without its special case, or no shortcut for a surplus of 0: only the conditions at the ends of `Long` fail;
- a plain `+` in place of `plusExact`: only the overflow test of part one fails;
- no limit on the starts: its own test and the random programs fail.
