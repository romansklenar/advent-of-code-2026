# Day 5: Rhythmic Factory (Kotlin)

Solution: [`Day05.kt`](../src/commonMain/kotlin/aoc/day05/Day05.kt) · tests:
[`Day05Test.kt`](../src/commonTest/kotlin/aoc/day05/Day05Test.kt) · other languages:
[Rust](../../rust/docs/day05.md), [Go](../../go/docs/day05.md), [Swift](../../swift/docs/day05.md),
[Python](../../python/docs/day05.md), [Elixir](../../elixir/docs/day05.md),
[Elm](../../elm/docs/day05.md), [Ruby](../../ruby/docs/day05.md),
[Rattle](../../rattle/docs/day05.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A display shows 0. The input is a row of buttons that change it: append digits (they replace a shown 0), multiply,
divide rounding down, replace some digits by others, read the octal form as a decimal number, delete the last digit.
Part one: the sum of the distinct values reachable in at most three presses, 0 included. Part two: the same for any
number of presses on a display of four digits, where a press with a longer result does nothing.

Rules the puzzle leaves open:

- a replacement goes from left to right without overlaps, and leading zeros of any result vanish;
- an operand is a run of digits. Its leading zeros count where it is appended, searched for or inserted;
- without buttons only 0 is reachable, so both parts give 0;
- malformed: an unknown button, a missing operand, a sign, a division by zero, an operand beyond `Long`. The last is the
  rule of this port and of Swift; for Go, Rust and Rattle it is unsupported on most buttons, but none of them
  limits the two sides of a replacement; Ruby computes with it;
- a value or a sum beyond `Long` is unsupported in part one. In part two such a press is beyond the display, so it
  does nothing;
- part one is unsupported beyond a million values, which takes about a hundred different buttons. The other ports
  document no such limit; without it a long input could fill the memory.

## Solution

- **Naive:** presses the labels on the display as text. Part one tries every sequence of three presses (it refuses
  more than 50 buttons), part two presses every button on every known value until nothing new appears.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Part one expands three levels
  with a `HashSet`, pressing only on values that are new. Part two is a breadth-first search over 0 to 9999 with a
  `BooleanArray`: O(V · b) for V reachable values and b buttons.
- **Best = reference:** part two stays under a millisecond (see the rejected attempts).

Both parts of the reference share one `press(shown, largest)`, which gives null for a result above `largest`: part one
passes `Long.MAX_VALUE` and turns null into an error, part two passes 9999 and skips it. The limit is tested before each
step is computed, so nothing can wrap around.

One search for both parts would be wrong. Part one has no display limit: `[60000] [/30000]` reaches 2 through a value
of five digits. A search with the limit still passes the example.

The naive version shares the tokenizer, the parser's check of the input and the library's `replace` and
`toString(radix)` with the reference. Tests with sums worked out by hand cover those.

## What Kotlin and the JVM brought

- **A sealed interface and `when`** make `press` one line per button, and the compiler checks that none is forgotten.
- **`Long?` with `?:` fits a press that may not work:** `?: unsupported(…)` in one part, `?: continue` in the other. A
  sentinel instead of null was not faster (below), so a possible boxing of the result costs nothing measurable here.
- **Text was the fastest simple way to the digits.** In Swift the way through `String` was slower than division;
  here lists of digits were 1.5× slower than `toString` and `replace`. A guess: a `List<Int>` holds objects, a short
  `String` is one compact array.
- **Trap: `toNumber()` accepts `+7` and `-7`,** so the digits are checked first. `isDigit()` would not do, as it accepts
  the digits of every script.
- **Trap: `*` wraps around silently**, even to a small number that the display could show.

## Measurements

One warm call on the real input, parsing included. Kotlin 2.5.0, JDK 25, Apple M4 Pro, load average 4.2 to 5.9 (other
agents working), so **provisional**. Two runs of the naive versions and of part one, three of the rest:

| Version | Part one | Part two | First call (one / two) |
|---|---|---|---|
| naive | 39 µs | 19–22 ms | 4–5 ms / 54–55 ms |
| **reference** | **3.2–3.3 µs** | **0.85–0.86 ms** | 3 ms / 11–13 ms |

One of the two naive runs of part two did not become steady.

Variants of part two, run in turns with the reference, three rounds, load average 5.5 to 5.9:

| Variant | Time | Against the reference |
|---|---|---|
| **the reference** | **0.85–0.86 ms** | |
| whole-number arithmetic, no objects per press | 0.48–0.49 ms | 1.8× faster |
| −1 instead of null for a press that does not fit | 0.88–0.90 ms | the same or slightly slower |
| digits as `List<Int>` instead of text | 1.27–1.28 ms | 1.5× slower |

## Rejected attempts

- **A best version of part two in whole numbers:** operands capped just above the display, digits taken off by
  division, an `IntArray` as the queue. It is 1.8× faster, but the reference does not take over a millisecond, and it
  needs about 100 lines and a second set of buttons.
- **Digits as `List<Int>`**, the first reference: slower, and longer by a replacement written by hand.

Not tried: a table of all results per button, and a bit set instead of the `BooleanArray`.

## Tests

`make test FILTER=Day05Test`: the example; every kind of button, with the reached values spelled out; replacements of
several digits and leading zeros; the display limit, and part one without it; no buttons; whitespace and `\r\n`;
malformed buttons and signs; an operand, a press of each growing kind and a sum beyond `Long`; too many buttons; 1 300
seeded random sets of buttons on which the versions agree; the accepted answers.

Checked by breaking the reference:

- the display limit in part one too: eight tests fail, but neither the example nor the accepted answers;
- leading zeros of an operand lost: the tests for appending and replacing and the random sets fail;
- the product compared with the limit only after multiplying: the overflow test and the random sets fail.
