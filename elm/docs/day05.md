# Day 5: Rhythmic Factory (Elm)

Solution: [`Day05.elm`](../src/Day05.elm) · tests: [`Day05Test.elm`](../tests/Day05Test.elm) · other languages:
[Rust](../../rust/docs/day05.md), [Go](../../go/docs/day05.md), [Swift](../../swift/docs/day05.md),
[Kotlin](../../kotlin/docs/day05.md), [Python](../../python/docs/day05.md), [Elixir](../../elixir/docs/day05.md),
[Ruby](../../ruby/docs/day05.md), [Rattle](../../rattle/docs/day05.md)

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
- `Malformed`: an unknown button, a missing operand, a sign, a division by zero, an operand beyond 2⁵³ − 1;
- `Unsupported` in part one: a value or a sum beyond 2⁵³ − 1. In part two such a press is beyond the display, so it
  does nothing;
- `Unsupported` in both parts: more than five million presses to try.

This is the contract of Swift and Kotlin with a smaller range of numbers: they have 64 bits. The limit differs too:
Kotlin, Python and Elixir limit the number of values in part one instead, and part two has no limit of this kind in any
other port.

## Solution

- **Naive:** presses the labels on the display as text. Part one tries every sequence of three presses, part two
  presses every button on every known display until nothing new appears. Both refuse more than 50 buttons.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Both parts share one `press`.
  Part one goes three rounds with a `Set`, pressing only on values that were new in the round before. Part two follows
  the values until none is left, with an `Array` of 10 000 truth values: O(V · b) steps for V reachable values and b
  buttons.
- **Best = reference:** both parts take less than 10 ms.

One search for both parts would be wrong, as part one has no display limit: `[60000] [/30000]` reaches 2 through a value
of five digits. A search with the limit still passes the example and the accepted answers.

**Why a limit on presses.** A limit on values alone does not bound the time: thousands of different divisions on many
values lead to hardly anything new. As a press shows at most one value, the limit on presses bounds the memory as well.
It allows 170 buttons in part one and 500 in part two, and more where values repeat.

The naive version shares the parser, the check of the range and the reading of digits with the reference, but not the
replacement, the octal form or the division. Tests with values worked out by hand cover what is shared.

## What Elm brought

- **A custom type and `case`** make `press` one line per button, and the compiler checks that none is forgotten.
- **`Result` serves both parts:** part one passes the error of a press on, part two skips that press.
- **`Array.get` gives a `Maybe`, which is the display limit:** a value beyond the display has no place in the array.
  So `Maybe.withDefault True (Array.get value known)` means "known, or does not fit".
- **`==` on a `Maybe` is expensive.** The first draft asked `Array.get value known == Just False`. That calls the
  generic comparison, which had 83 % of the samples in a profile, and part two took about twice as long.
- **`Array` is a tree here, not a block of memory,** and every `Array.set` copies a branch. It is still faster than a
  `Set`, whose every lookup goes through several generic comparisons.
- **`//` keeps 32 bits,** so division, backspace and octal use `Checked.floorDiv`.
- **`Text.toNumber` accepts a sign,** so the digits are checked first. `Char.isDigit` knows only ASCII digits.

## Measurements

One warm call on the real input, parsing included, two runs each. Node 26.15.1, Elm 0.19.3, Apple M4 Pro, load average
6.1 to 7.7 (other agents working), so **provisional**:

| Version | Part one | Part two | First call (one / two) |
|---|---|---|---|
| naive | 198–199 µs | 234–240 ms | 3.1 ms / 255–264 ms |
| **reference** | **29–30 µs** | **6.2–6.5 ms** | 1.1 ms / 15–16 ms |

One of the two naive runs of part two did not become steady.

Variants of part two, run in turns with the reference, two rounds, load average 8.3 to 6.7:

| Variant | Time | Against the reference |
|---|---|---|
| arithmetic on capped operands, `Array` | 2.0–2.1 ms | 3.1× faster |
| arithmetic on capped operands, `Set` | 5.6–5.9 ms | 1.1× faster |
| **the reference: text, `Array`** | **6.2–6.5 ms** | |
| text, `Set` | 9.3–9.8 ms | 1.5× slower |

Made-up unfavourable inputs, one cold call each, load average 6 to 8: 168 appending buttons took 2.8 to 4.9 s in part
one, at the edge of the limit. In part two 500 buttons that reach every value took 0.5 to 0.8 s, and 100 kB of buttons
with very long replacements 1.3 s; the worst found later, 480 buttons that append some 200 digits each, 3.7 s. 100 kB of
short buttons are refused within a second.

## Rejected attempts

- **Arithmetic instead of text:** operands capped just above the display, digits taken off by division. It is 3.1×
  faster, but the reference takes less than 10 ms, and it needs a second set of buttons.
- **One search with a `Set` for both parts,** with the display limit as an argument: one function less, but 14 to 15
  ms in part two (measured in an earlier run at load 6 to 9), and not the shared algorithm.

Not tried: a table of all results per button.

## Tests

`make test FILTER=day05`: the example; every kind of button, with the reached values spelled out; replacements of
several digits and leading zeros; the display limit, and part one without it; no buttons; blanks and `\r\n`; 32
malformed buttons; the edge of the range for operands, values and the sum, and values beyond 32 bits; the limit on
presses, exactly and with many buttons; 550 seeded random sets of buttons on which the versions agree; the accepted
answers.

Checked by breaking the reference:

- leading zeros of an appended operand lost: the test for them and the random sets fail;
- `//` in the division: only the two tests with large quotients fail;
- the display limit in part one too: twelve tests fail, but neither the example nor the accepted answers;
- signs accepted by the parser: seven of the malformed buttons fail;
- the product not checked: nothing fails, and nothing can. In part one such a value is in the set, so the sum leaves the
  range too; in part two it does not fit the display. The check stays, as it says what is meant.
