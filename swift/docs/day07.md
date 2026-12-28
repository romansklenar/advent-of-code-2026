# Day 7: Lava Flows (Swift)

Solution: [`Day07.swift`](../Sources/AdventOfCode/Day07/Day07.swift) · tests:
[`Day07Tests.swift`](../Tests/AdventOfCodeTests/Day07Tests.swift) · other languages:
[Rust](../../rust/docs/day07.md), [Go](../../go/docs/day07.md),
[Kotlin](../../kotlin/docs/day07.md), [Python](../../python/docs/day07.md),
[Elixir](../../elixir/docs/day07.md), [Elm](../../elm/docs/day07.md),
[Ruby](../../ruby/docs/day07.md), [Rattle](../../rattle/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line places a named location: at fixed coordinates, at an offset from another location, or
exactly halfway between two others. Part one wants the position of `SHOVEL`, part two that of `X`,
as `x,y`.

The puzzle calls the names unique, but the real input describes many locations more than once, and
`X` has no line of its own: it is only an endpoint of a midpoint line. So a line is not a definition
but an equation, and the answer comes from all of them together. Errors:

- a line of another form, a name not in capital letters, a number that does not fit an `Int`:
  `malformed`;
- lines that contradict each other, also far from the target: `malformed`;
- a target that is missing (also in an empty input), not uniquely determined, or determined but not
  on integer coordinates: `noAnswer`, as in the Go port (Rattle calls the last case unsupported);
- a fraction beyond `Int` on the way: `unsupported`.

## Solution

Every line is an expression that equals zero: `A + d - Z`, `p - Z` or `A + B - 2Z`. Both axes have the
same coefficients, so one elimination solves both. Solving an expression for one location gives that
location's *definition*, a point plus multiples of other locations. The target is uniquely
determined exactly when its definition mentions no other location.

- **Naive:** eliminate in a fixed order, the target last. Each statement is reduced by the
  definition of its highest location until that one is still undefined. As the target comes last, its
  definition can mention nothing else, and nothing is substituted back.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Replace every
  defined location in a new statement, then solve it for a location with the coefficient ±1 if there
  is one. Older definitions are left stale and are brought up to date, in place, only when they are
  read. An explicit stack does that, since a chain of stale definitions can be as long as the input.
- **Best = reference:** a part takes under a millisecond.

The naive version shares the parser, the expressions and the fractions with the reference. The
tests check those against fixed answers and against randomly placed locations.

## What Swift brought

- **No rational type in the standard library.** A nested `Fraction` struct takes about 50 lines.
  Operators may throw, so checked arithmetic still reads like arithmetic:
  `try x + definition.x * factor`.
- **Integer literals:** `ExpressibleByIntegerLiteral` lets the code say `add(-2, place)` and
  `x == 0` with fractions.
- **`Int.min` traps in `abs`, in negation and in division by -1.** The greatest common divisor
  works on `magnitude` (a `UInt`), and denominators are always positive.
- **Writing `Z` with a negative coefficient** (`p - Z = 0`) means that the coordinates in the text are
  never negated by the parser, so a target placed directly at `Int.min` works. Other uses of
  `Int.min` may still need its negation and are refused.
- **Terms are an array, not a Dictionary.** Expressions are short, and the order of the terms chooses
  the pivot, so a Dictionary would make the work, and possibly an overflow, differ between runs.

## Measurements

One call on the real input, parsing included, `bench 7`. Swift 6.4, Apple M4 Pro, load average about
4.5 (other work running), so **provisional**; the middle of three runs:

| Version | Part one | Part two |
|---|---|---|
| naive | 708 µs | 696 µs |
| **reference** | **780 µs** | **788 µs** |
| rejected: reference, always solving for the first location | 770 µs | 779 µs |

The rejected variant ran alternately with the reference; the difference is within the noise. In a
short profile about 70 % of the reference's samples were in the parser, mostly in splitting lines
into words and numbers and in the Dictionary of names.

The naive version wins on the real input but not in general. On made-up inputs, a chain of n offsets
followed by the same true line about its two ends, n times:

| n | naive | reference |
|---|---|---|
| 1,000 | 35 ms | 1.6 ms |
| 2,000 | 143 ms | 3.3 ms |
| 4,000 | 592 ms | 6.4 ms |

The naive version walks the whole chain for each repeated line (quadratic); the reference updates
the chain once (linear). On chains of n offsets with 2n midpoints on one end, both were linear
(naive 9 ms, reference 12 ms at n = 4,000).

## Rejected attempts

- **The first version** kept only the statements connected to the target, numbered outwards from it,
  and eliminated the farthest first, with Dictionary rows. It gave both answers (1.2 and 1.9 ms), but
  missed contradictions elsewhere in the input.
- **Solving for the first location instead of a ±1 one** is no slower here, although it was about
  1.5× slower in Ruby. Our guess: a `Fraction` is a pair of integers that costs no allocation, whole
  or not. The ±1 rule stays, as it is the shared algorithm and keeps the numbers small.
- Not tried: a hand-written byte parser, the obvious place to gain time.

## Tests

`make test FILTER=Day07Tests`: both examples (`07-2.txt` is our own; the puzzle has none for part
two); statements read backwards; cycles, which give thirds; exact halves on the way; undetermined and
missing targets; a location repeated within a line; repeated descriptions that agree or contradict
each other; whitespace, `\r\n` and signs; malformed lines; coordinates at both ends of `Int`;
doubling and halving chains beyond `Int`; a chain of 20,000 stale definitions; 3,000 seeded random
maps, each with and without a false line, where both versions agree and any answer must be the
place the statements were made from.

Checked by breaking the code: without the uniqueness check, without the contradiction check in the
reference, or without the final update of the target, the fixed tests and the random maps fail.
