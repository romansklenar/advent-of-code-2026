# Day 7: Lava Flows (Kotlin)

Solution: [`Day07.kt`](../src/commonMain/kotlin/aoc/day07/Day07.kt) · tests:
[`Day07Test.kt`](../src/commonTest/kotlin/aoc/day07/Day07Test.kt) · other languages:
[Rust](../../rust/docs/day07.md), [Go](../../go/docs/day07.md), [Swift](../../swift/docs/day07.md),
[Python](../../python/docs/day07.md), [Elixir](../../elixir/docs/day07.md),
[Elm](../../elm/docs/day07.md), [Ruby](../../ruby/docs/day07.md),
[Rattle](../../rattle/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line places a named location of the plane: at fixed coordinates, at an offset from another location, or exactly
halfway between two others. Part one wants the position of `SHOVEL`, part two that of `X`, as `x,y`.

The puzzle calls the names unique, but the real input describes some locations more than once, and `X` has no line of
its own: it is only an endpoint of a halfway line. So a line is not a definition but an equation, and the answer comes
from all of them together. Errors:

- a line of another form, a name not in capital letters, a number that does not fit a `Long`, or lines that contradict
  each other, also far from the target: malformed;
- a target that is missing (also in an empty input), not uniquely determined, or not at whole coordinates: no answer;
- a fraction beyond `Long` on the way: unsupported. The versions eliminate in different orders, so close to the limit one
  may answer where the other refuses.

## Solution

Every line is an equation "sum of factor · location = point": `Z = p`, `Z − A = d` or `2Z − A − B = 0`. Both axes have
the same factors, so one elimination solves both. The target is uniquely determined exactly when the equation solved
for it mentions no other location.

- **Naive:** Gauss-Jordan elimination. A newly solved location disappears from all the earlier equations at once, so
  each new line goes through all of them. It refuses more than 2 000 lines as unsupported.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A new equation loses every
  location that is already solved and is then solved for one with the factor 1 or −1 if there is one. Older equations
  are left stale and are brought up to date in place only when one is needed. An explicit stack does that, as a chain of
  stale equations can be as long as the input.
- **Best = reference:** a part takes under a millisecond.

Both versions share the parser, the equations and the fractions, so tests with fixed answers and with locations placed
at random check those.

## What Kotlin and the JVM brought

- **A rational number is a short data class.** With `operator fun plus`, `times` and `unaryMinus` the elimination reads
  like the formula: `x += solution.x * factor`. `==` compares by value, which is right as fractions are in lowest terms.
- **Integers wrap around silently**, so every operation on a numerator goes through `timesExact`, `plusExact` or
  `minusExact`. `absoluteValue` is safe only in the greatest common divisor: it cannot exceed the denominator, which is
  positive, so it is never `Long.MIN_VALUE`.
- **`LinkedHashMap` for the factors, on purpose:** the order of the names decides which location an equation is solved
  for. With a `HashMap` the amount of work, and possibly an overflow, would depend on the hash order.
- **Coordinates are never negated by the parser**, so a target placed directly at `Long.MIN_VALUE` works. Where the
  elimination has to change its sign, the input is unsupported.

## Measurements

One warm call on the real input, parsing included, `make bench DAYS=7`, one run. Kotlin 2.5.0, JDK 25, Apple M4 Pro,
load average 2.9 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 3.46 ms | 3.36 ms | 21–22 ms |
| **reference** | **345 µs** | **345 µs** | 15 ms |

Variants of the reference, part one, in turns with it, three rounds, load average 5.9:

| Variant | Time |
|---|---|
| **the reference itself** | **347–392 µs** |
| solved for the first location, whatever its factor | 344–380 µs |
| factors in a list instead of a `LinkedHashMap` | 302–384 µs |
| parsing alone | 158–161 µs |

So parsing takes over 40 % of the time.

On a made-up input, a chain of n offsets followed n times by the same true line about its two ends, the reference stays
about linear (load average 5.3 to 5.7, one run each):

| n | naive | reference |
|---|---|---|
| 500 | 7.60 ms | 0.28 ms |
| 5,000 | refuses | 2.76 ms |
| 20 000 | refuses | 12.9 ms |
| 40 000 | refuses | 28.1 ms |

## Rejected attempts

- **Solving for the first location instead of one with the factor ±1** was 1 to 4 % faster in each round, within the
  noise. The rule stays: it is the shared algorithm and keeps whole numbers whole.
- **Factors in a list** were 2 to 13 % faster, but need a search by name written by hand, and an equation with many
  locations would take quadratic time.

## Tests

`make test FILTER=Day07Test`: both examples (`07-2.txt` is our own; the puzzle has none for part two); lines read
backwards; cycles, also one that gives thirds; a location twice in one line; halves on the way and as a result; targets
that are missing or not determined; repeated lines that agree or contradict each other; whitespace, `\r\n` and signs;
malformed lines; both ends of `Long`; sums, doubling and halving chains beyond `Long`;
chains of 20 000 offsets in the worst order, shuffled, and with the repeated line above (reference only); 3 000 seeded
random inputs, some with a false line, on which both versions agree and any answer without a false line must be the
place the lines were made from; the accepted answers.

Checked by breaking the code:

- the target's equation is not brought up to date at the end: the examples, the cycles, the long chains, the random
  inputs and others fail;
- stale equations are used for new lines: the cycles, the random inputs and the accepted answers fail;
- no check that the target is unique, in both versions: the test of undetermined locations and the random inputs fail;
- the reference ignores contradictions: the tests of repeated lines and of a location twice in one line, and the random
  inputs fail.
