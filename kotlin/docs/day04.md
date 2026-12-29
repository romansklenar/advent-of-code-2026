# Day 4: Perilous Pier (Kotlin)

Solution: [`Day04.kt`](../src/commonMain/kotlin/aoc/day04/Day04.kt) · tests:
[`Day04Test.kt`](../src/commonTest/kotlin/aoc/day04/Day04Test.kt) · other languages:
[Rust](../../rust/docs/day04.md), [Go](../../go/docs/day04.md), [Swift](../../swift/docs/day04.md),
[Python](../../python/docs/day04.md), [Elixir](../../elixir/docs/day04.md),
[Elm](../../elm/docs/day04.md), [Ruby](../../ruby/docs/day04.md),
[Rattle](../../rattle/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A barcode is a line of six colours (`r o y g b v`), with `?` where the colour is illegible. A printer repeats a list
of instructions, one colour each, until the barcode is long enough. How short can the list be if every legible colour
must come out right? Part one: the sum over all lines. Part two: all lines joined are one barcode; the length of its
list.

With `count` instructions the same one prints the positions `i`, `i + count`, `i + 2 · count`, …, so these must not
show two different legible colours. We look for the smallest such `count`.

- One barcode per line. Whitespace around a line and blank lines are ignored, `\r\n` is accepted.
- Any other character is malformed, also whitespace inside a line (as in Go, Swift and Rattle; in Rust and Ruby it
  separates barcodes) and a `\r` in the middle of one.
- An input without barcodes is 0 in part one, an empty sum, and has no answer in part two.
- A list is never longer than its barcode, so both answers are at most the length of the input and an `Int` is enough.

## Solution

Both versions try 1, 2, … instructions and take the first number that suffices; one per position always does. There is
no smaller limit, as `rrr…rg` needs them all. They differ in the check:

- **Naive:** does what the puzzle describes. It writes the list, taking for each instruction the first legible colour
  it has to print, prints the list and compares the print with the barcode.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). It follows one instruction at a
  time through its positions and stops at the first legible colour that differs from the first legible one. It needs no
  list, and a wrong number usually fails within the first few instructions.
- **Best = reference:** both parts take about 0.2 ms.

Both checks are O(n · answer) at worst for n positions; the naive one always takes that long. The parser and the
search are shared, so tests with fixed answers check those.

**The trap:** a `?` matches everything, but matching is not transitive. Comparing with the previous position accepts
`r?g` with one instruction, and comparing with the first position, legible or not, accepts `?rg` with one.

## What Kotlin and the JVM brought

- **`for (position in first..<barcode.length step count)` costs no more than a `while` loop** (below), so the hot
  loop can stay readable.
- **The check is a parameter:** `fewestInstructions` is `inline`, so `::isConsistent` and `::printsCorrectly` become
  direct calls (what that saves was not measured).
- **`(1..n).first { … }` throws on an empty range.** The parser therefore never returns an empty barcode, and part two
  checks for a joined one with `ifEmpty { noAnswer(…) }`.
- **`lineSequence()` and `trim()` accept more than expected.** The first also ends a line at a lone `\r`, the second
  also drops Unicode spaces such as U+00A0. `split('\n')` and `trim { it <= ' ' }` keep both malformed.
- **The first call takes about 7 ms**, some 35 times the warm one; the likely reason is that the JVM starts by
  interpreting (not profiled).

## Measurements

One warm call on the real input, parsing included, the harness's `bench` in a process per line. Kotlin 2.5.0, JDK 25,
Apple M4 Pro, load average 4.7 to 5.5 (other work running), so **provisional**. The naive version ran twice, all
others three times, in turns:

| Version | Part one | Part two |
|---|---|---|
| naive | 442–476 µs | 172 ms |
| **reference** | **192–206 µs** | **201–209 µs** |
| the parser alone | 133–139 µs | 156–157 µs |
| rejected: `while` loops instead of `step` | 190–198 µs | 194–232 µs |
| rejected: parsing with the shared `linesOfWords` | 227–278 µs | 242–258 µs |
| rejected: left to right with an array of colours | 198–217 µs | 1.21–1.25 ms |
| rejected: the check as one lazy sequence² | 255–261 µs | 242–253 µs |

² Later, twice in turns with the reference (187–208 and 197–216 µs), load average about 6.

Reading and checking the lines is thus about two thirds of part one and three quarters of part two.

## Rejected attempts

- **`while` loops** make no difference beyond the noise and take more lines. Only on barcodes of about 50 000 colours and
  more the `step` loop was up to five times slower (4 s against 0.8 s for one call; the reason was not examined).
- **The check as one lazy sequence** ("all legible colours equal the first one", an idea from a public solution, see
  [`community.md`](community.md)) is half as long, but about a quarter slower, and on a barcode of 50 000 colours one
  call took 2 to 18 s.
- **`linesOfWords`** plus "exactly one word per line" is the shortest parser, but makes the whole part about 1.1 to 1.4
  times slower.
- **Left to right:** go through the barcode once per number of instructions and note each instruction's colour in a
  `CharArray` until one contradicts it. The naive versions of Rust, Go, Swift and Ruby work like this. On short
  barcodes it is about as fast as the reference, on the long one six times slower: a contradiction shows up only after
  at least `count` positions.

Not tried: bit planes that compare all shifts at once, as in Rust's best variant, and solving equal barcodes only once,
as in Ruby's. The search is the smaller share, so they could save little.

## Tests

`make test FILTER=Day04Test`: the examples of both parts; single barcodes, among them the `?` traps; a list as long as
a barcode of 1 501 colours; lines whose joining changes the answer; blank lines, `\r\n`, spaces and tabs; input without
barcodes; malformed characters, also whitespace and a `\r` inside a line; 1 000 seeded random documents on which both
versions agree; the accepted answers. The random documents print a short list, hide a part of it and at times show a
wrong colour, because independent random colours nearly always need a list about as long as the barcode.

Checked by breaking the code:

- comparing with the previous position, or with the first one even if illegible: the `?` traps, the examples, the
  random documents and the accepted answers fail;
- giving up at 1 000 instructions: the test with the long list fails;
- `lineSequence()` in place of `split('\n')`, or a plain `trim()`: only the test of malformed characters fails.
