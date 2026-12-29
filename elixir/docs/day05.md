# Day 5: Rhythmic Factory (Elixir)

Solution: [`day05.ex`](../lib/aoc/day05.ex), best: [`day05/best.ex`](../lib/aoc/day05/best.ex) · tests:
[`day05_test.exs`](../test/aoc/day05_test.exs) · other languages: [Rust](../../rust/docs/day05.md),
[Go](../../go/docs/day05.md), [Swift](../../swift/docs/day05.md), [Kotlin](../../kotlin/docs/day05.md),
[Python](../../python/docs/day05.md), [Elm](../../elm/docs/day05.md), [Ruby](../../ruby/docs/day05.md),
[Rattle](../../rattle/docs/day05.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A display shows 0. The input is a row of buttons that change it: append digits (they replace a shown 0), multiply,
divide rounding down, replace some digits by others, read the octal form as a decimal number, delete the last digit.
Part one: the sum of the distinct values reachable in at most three presses. Part two: the same for any number of
presses on a display of four digits, where a press with a longer result does nothing.

Rules the puzzle leaves open, as in Swift and Kotlin:

- a replacement goes from left to right without overlaps, and leading zeros of any result vanish;
- an operand is a run of digits. Its leading zeros count where it is appended, searched for or inserted;
- without buttons both parts give 0; an unknown button, a missing operand, a sign and `[/0]` are `:malformed`.

**Differences from the other ports:**

- Integers are exact, so a large number on a button is no error, and part one computes with it, as in Ruby. The other
  ports refuse it.
- Part one is `:unsupported` when it reaches a value of more than 1 000 digits or more than a million values. Kotlin
  has the second limit too. The first is needed here because nothing overflows: a replacement of a digit by many can
  multiply the length of the value with every press.

## Solution

- **Naive:** presses the labels on the display as text. Every round presses every button on every known value, three
  rounds in part one, until nothing new appears in part two. It refuses an input of more than 300 bytes. It shares the
  check of the input and the library's replacement and octal form with the reference; sums by hand cover those.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md) with one `press/3` on integers
  for both parts. Part one presses three times, each time only on the values that are new. Part two is a breadth-first
  search over 0 to 9999, O(V · b) for V reachable values and b buttons. The set is a `MapSet`, by the rule of this
  port, where `algorithms.md` and the other ports have an array of booleans.
- **Best:** part two only. The same search with `:atomics` as the array of flags; the octal form and the replacement
  of a single digit work by division, without text. Every other button goes through the reference's `press/3`.

One search for both parts would be wrong: `[60000] [/30000]` reaches 2 through a value of five digits, which only
part one can show. A search with the display limit in both parts still passes the example.

## What Elixir and the BEAM brought

- **A tagged tuple per button** and one clause of `press/3` for each: the puzzle's list of buttons, line by line.
- **0 is true.** Only `nil` and `false` are not, so the filter `new = press(…)` in a `for` drops the presses that do
  not fit and keeps a 0.
- **`for … reduce:`** runs over all pairs of value and button with an accumulator, without nested functions. It cannot
  stop early, so part one, which can fail, uses `Aoc.Result.reduce/3`.
- **Exact integers move the problem** from overflow to memory: the two limits above replace the overflow checks.

## Measurements

One warm call on the real input, parsing included. Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average 6.2 to 7.6
(other work running), so **provisional**. `bench 5`, three runs in turns, two of the naive versions:

| Version | Part one | Part two | First call (one / two) |
|---|---|---|---|
| naive | 84–86 µs | 148–158 ms | 6 ms / 158–159 ms |
| **reference** | **27–28 µs** | **6.4–6.5 ms** | 3–4 ms / 10–13 ms |
| best | – | **1.12–1.16 ms** (5.6×) | – / 4 ms |

How the best version came about: part two, two rounds in turns, load average 7.5 to 7.7. This table and the next come
from a timing loop of our own (median of 15), not from `bench`:

| Variant | Time |
|---|---|
| the reference | 6.8–7.3 ms |
| division instead of text, still a `MapSet` | 3.3 ms |
| `:atomics` instead of the `MapSet`, still text | 3.6–4.1 ms |
| both | 0.93–1.05 ms |

The last row has its own copy of every press; the version kept calls the reference's for the simple buttons, which is
slightly slower but much shorter.

The limits of part one: 121 buttons with 303 digits each were refused after 1.7 s, with about 750 MB in use. A result
is built before its length is checked, so one press can take 1 000 times the size of its button: 1 GB for one of 1 MB.

Part two has no limit, as it knows only 10 000 values. But each of them goes through the text of every replacement, so
a very long button costs up to 10 000 times its length: half a second for one of 50 000 zeros and a 5.

## Rejected attempts

Part two of the reference, two rounds in turns with it (6.5–6.8 ms, load average 6.1 to 8.0):

| Variant | Time |
|---|---|
| digits as a list (`Integer.digits/1`), a replacement by hand | 4.3–4.5 ms |
| the pattern of a replacement compiled once | 5.4–5.8 ms |
| a replacement by hand on the binary, or the octal form through a list | 6.5–6.9 ms |
| the values as text throughout | 10.2 ms |

- **Digits as a list** are 1.5× faster, but need 12 lines for a replacement written by hand.
- **The compiled pattern** saves about a sixth, too little to hide the digits of a button behind an opaque term.
- **A plain `Map` instead of the `MapSet`:** 6.4–6.7 ms against 6.8–7.3 ms, not worth it.
- **Not tried:** a tuple or an integer as a bit set. Both are copied on every change.

## Tests

`make test FILTER=day05`: the example; every kind of button with the reached values worked out by hand; buttons on a
shown 0; leading zeros; replacements without overlaps; the display limit, and part one without it; no buttons;
a replacement of 400 000 digits, which best must leave to the reference;
blanks and `\r\n`; malformed buttons; numbers of 40 digits; both limits of part one from both sides; 250 seeded random
sets of buttons with few different digits; the accepted answers.

Checked by breaking the code:

- the display limit in part one too: seven tests fail, but not the example;
- only the first match replaced: seven tests fail;
- the leading zeros of an appended operand lost: only their own test and the random sets fail;
- 9999 refused by the best version: the test of the display limit and the example fail, among others.
