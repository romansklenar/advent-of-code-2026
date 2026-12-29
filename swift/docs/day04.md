# Day 4: Perilous Pier (Swift)

Solution: [`Day04.swift`](../Sources/AdventOfCode/Day04/Day04.swift) · tests:
[`Day04Tests.swift`](../Tests/AdventOfCodeTests/Day04Tests.swift) · other languages:
[Rust](../../rust/docs/day04.md), [Go](../../go/docs/day04.md),
[Kotlin](../../kotlin/docs/day04.md), [Python](../../python/docs/day04.md),
[Elixir](../../elixir/docs/day04.md), [Elm](../../elm/docs/day04.md),
[Ruby](../../ruby/docs/day04.md), [Rattle](../../rattle/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A barcode is a line of colours (`r o y g b v`), with `?` where the colour is illegible. A printer
repeats a list of colours until the barcode is long enough. How short can the list be, if every
legible colour must come out right? Part one: the sum over all lines. Part two: all lines joined are
one barcode; the length of its list.

In other words, the smallest period: positions `i`, `i + p`, `i + 2p`, … are printed by the same
instruction, so they must not show two different legible colours.

- The whitespace around a line is ignored, blank lines are skipped, `\r\n` is accepted.
- Any other character, also whitespace inside a line, is `malformed`.
- An empty input is 0 in part one (an empty sum) and `noAnswer` in part two (no barcode to print).
- Nothing can overflow: a list is never longer than its barcode, so the sum is at most the size of
  the input.

## Solution

Both versions try the lengths 1, 2, … and take the first that can print the barcode; the length of the
barcode itself always can. There is no smaller limit, as the list can be that long (`rrr…rg`). They
differ in the check, a function passed in:

- **Naive:** read the barcode from left to right and fill in the list of instructions, until a legible
  colour contradicts the one already there. Allocates a list for each length.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Take one
  instruction at a time and follow it through its repetitions, comparing with the first legible colour.
  No list is needed, and a wrong length usually fails within the first few instructions.
- **Best = reference:** both parts take well under a millisecond.

Both checks are O(n · p) at worst for a barcode of length n and answer p. The parser and the search
are shared, so the tests check them against fixed answers.

The trap: "matches" is not transitive. A `?` matches both `r` and `g`, which do not match each other.
Comparing neighbours in a class accepts `r?g` with one instruction, and comparing with the first
position, even if illegible, goes wrong on `?rg`.

## What Swift brought

- **`ArraySlice` fits the parsing:** the input becomes one array of bytes and every barcode a slice of
  it, without a copy. A slice keeps the indices of its array, so the check starts from
  `barcode.indices`, not from 0.
- **`(1..<count).first { … } ?? count`** says "the first length that works, else all of it" without a
  force unwrap. The range traps for a count of 0, so the parser never returns an empty barcode and
  part two checks for one.
- **One library call made part one 3.8× slower.** `trimmingPrefix(while:)` comes from the string
  processing library and was not specialised for bytes: the profile was full of runtime
  type-metadata lookups (`getCache`, `getGenericContext`), for every line. `drop(while:)` does the
  same for a slice and is compiled into our code. Nothing in the source hints at the difference.
- **`joined()` beats appending to a slice.** `reduce(into: Barcode()) { $0 += $1 }` made part two
  about 1.7× slower than `Barcode(lines.joined())`, which is also simpler.
- **No character literals for bytes:** a set of them is written `Array("roygbv".utf8)`, a single one
  `UInt8(ascii: "?")`.

## Measurements

One call on the real input, parsing included, `bench 4`. Swift 6.4.2, Apple M4 Pro, load average 9–12
(other work running), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive | 615–620 µs | 1.70–1.77 ms |
| **reference** | **178–180 µs** | **202–205 µs** |
| rejected: reference, appending the lines to a slice | 177–192 µs | 336–353 µs |
| rejected: the same, with `trimmingPrefix(while:)` | 674 µs | 866 µs |

The two ways of joining were run alternately; the last row is a single run of the first version, under
a similar load. Parsing alone took about 130 µs of part one (one run with the search removed), so the
search is the smaller share.

The naive check is slower in part one although the barcodes are short; we did not
profile why.

## Rejected attempts

- **`trimmingPrefix(while:)` and appending to a slice:** see above.

Not tried: bit planes that compare all shifts at once, as in Rust's best variant, and solving each
distinct barcode only once, as in Ruby's. With parsing as the larger share they would not pay for
their code.

## Tests

`make test FILTER=Day04Tests`: the examples of both parts; single barcodes, among them the `?` traps
(`?rg`, `r?g`, `r?r?g`); a list as long as a barcode of 5001 colours; inputs where joining the lines
changes the answer; empty input; blank lines, `\r\n`, spaces and tabs; malformed characters, also
whitespace inside a line; 500 seeded random documents on which both versions agree. Those repeat a
short list, hide a part of it and sometimes print a wrong colour, because independent random colours
nearly always need a list about as long as the barcode.

Checked by breaking the reference: when it compares with the first position even if illegible, or with
the previous position, the examples, the single barcodes and the random documents fail.
