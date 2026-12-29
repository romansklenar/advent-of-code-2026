# Day 5: Rhythmic Factory (Swift)

Solution: [`Day05.swift`](../Sources/AdventOfCode/Day05/Day05.swift), best:
[`Day05Best.swift`](../Sources/AdventOfCode/Day05/Day05Best.swift) · tests:
[`Day05Tests.swift`](../Tests/AdventOfCodeTests/Day05Tests.swift) · other languages:
[Rust](../../rust/docs/day05.md), [Go](../../go/docs/day05.md),
[Kotlin](../../kotlin/docs/day05.md), [Python](../../python/docs/day05.md),
[Elixir](../../elixir/docs/day05.md), [Elm](../../elm/docs/day05.md),
[Ruby](../../ruby/docs/day05.md), [Rattle](../../rattle/docs/day05.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A display shows a number, at first 0. The input is a row of buttons that change it: append digits
(they replace a displayed 0), multiply, divide rounding down, replace one run of digits by another,
read the octal form as a decimal number, delete the last digit. Part one: the sum of the distinct
values reachable in at most three presses, 0 included. Part two: the same for any number of presses, on
a display of four digits where a press with a longer result does nothing.

Rules the puzzle leaves open, as in the other ports:

- an operand is a run of digits; its leading zeros count when it is appended, replaced or searched for;
- a replacement goes from left to right, without overlaps, and leading zeros of the result disappear;
- no buttons: only 0 is reachable, so both parts give 0;
- a division by zero, a signed number and an unknown button are `malformed`. So is an operand beyond
  `Int`, by the rule of this port; Go, Rust and Rattle call that one unsupported;
- a value or a sum beyond `Int` is `unsupported` in part one. In part two such a press does nothing.

## Solution

- **Naive:** presses the button labels on the display as text (`String.replacing`,
  `String(_, radix: 8)`). Part one tries every sequence of three presses, part two presses every
  button on every known value until nothing new appears. Only the tokenizer and the parser's check of
  the input are shared with the reference.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). One `press`
  in checked arithmetic for both parts. Part one expands three levels with a `Set`; part two is a
  breadth-first search over 0...9999 with a `[Bool]`. O(V · b) for V reachable values and b buttons.
- **Best:** part two only. The same search, but a replacement and the octal reading take the digits off
  the number by division, without an array. Operands are capped just above the display, so no
  press can overflow and none needs a check. Part one stays with the reference: it takes microseconds.

One search for both parts would be wrong: part one has no display limit, so `[9999] [*2]` reaches
values far beyond four digits. A cut part-two search can still pass the example.

## What Swift brought

- **An enum with associated values** is the button, and `switch` as an expression makes `press` one line
  per button. The compiler checks that no button is forgotten.
- **A throwing function serves both parts:** part one passes the overflow of `press` on, part two writes
  `try?`, because beyond `Int` is also beyond the display.
- **Appending digit by digit covers every case:** a displayed 0 needs no special case, leading zeros
  count, and there is no power of ten that could overflow when the result would not.
- **Trap: `Int("+9")` and `Int("-9")` parse.** The digits must be checked first.
- **Trap: an enum case and a function around it cannot share a name.** Inside the enum, `octal(shown)`
  means the case `.octal`; the function had to be called `octalReading(of:)`.
- **What it cost:** `[UInt8]` is an allocation per replacement and octal reading. In a profile of the
  first reference the conversion of integers to `String` was at the top.

## Measurements

One call on the real input, parsing included, `bench 5`, median of three runs. Swift 6.4, Apple M4
Pro, load average about 12 (other agents building), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive | 379 µs | 235 ms |
| **reference** | **9.2 µs** | **1.19 ms** |
| best | – | **0.29 ms** (4.0×) |

The first reference took the digits from `String(value, radix:).utf8`. Run alternately with the
current one, three times each at a load of about 8 (medians):

| Digits of the reference | Part one | Part two |
|---|---|---|
| `String(value, radix:).utf8.map` | 10.9 µs | 1.96 ms |
| **division by the radix** | **9.1 µs** | **1.15 ms** |

## Rejected attempts

- **Digits through `String`:** one line instead of eight, but part two was about 1.7× slower.
- **A naive version with the parsed buttons:** the first draft pressed the same `Button` enum as
  the reference. Its part two was faster (about 62 ms in one `solve` run), but the labels as text
  share less code, so they are the better oracle.

Not tried: a table of all 10,000 results per button, and a bit set instead of `[Bool]`.

## Tests

`make test FILTER=Day05Tests`: the example; every kind of button with the reached values spelled
out; replacements of several digits; leading zeros; the display limit, and part one without it; no
buttons; blank lines, tabs and `\r\n`; malformed tokens; overflow of a press and of the sum in part
one, and the same huge operands in part two; 120 seeded random button sets on which all versions
agree. The random sets use few different digits, so that replacements often match.

Checked by breaking the code: a replacement that skips one digit after a match fails the tests for
replacements and the random sets; a display limit in part one fails five tests; too low a cap in the
best version also fails five.
