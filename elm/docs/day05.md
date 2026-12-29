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
- **Best = reference:** the only faster variant needs a second set of buttons (below).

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

One warm call on the real input, parsing included, on the quiet VM of [`docs/benchmarks.md`](../../docs/benchmarks.md)
(Node 26.15.1, one version after another):

| Version | Part one | Part two | First call | After elm-optimize-level-2 |
|---|---|---|---|---|
| naive | 439 µs | 504 ms | 10.2 ms / 568 ms | 367 µs / 429 ms |
| **reference** | **67.7 µs** | **16.0 ms** | 2.21 ms / 39.1 ms | 54.3 µs / 15.8 ms |

Variants compared with the reference during development, so given only as ratios:

| Variant of part two | Against the reference |
|---|---|
| arithmetic on capped operands, `Array` | 3.1× faster |
| arithmetic on capped operands, `Set` | 1.1× faster |
| text, `Set` | 1.5× slower |

Made-up unfavourable inputs, one first call each, on the VM: 168 appending buttons, at the edge of the limit, take
6.49 s in part one; 500 appending buttons take 443 ms in part two.

## Rejected attempts

- **Arithmetic instead of text:** operands capped just above the display, digits taken off by division. It is 3.1×
  faster, but saves only milliseconds and needs a second set of buttons.
- **One search with a `Set` for both parts,** with the display limit as an argument: one function less, but
  more than twice as slow in part two, and not the shared algorithm.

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
