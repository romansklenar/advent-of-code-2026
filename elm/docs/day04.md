# Day 4: Perilous Pier (Elm)

Solution: [`Day04.elm`](../src/Day04.elm) · tests: [`Day04Test.elm`](../tests/Day04Test.elm) · other languages:
[Rust](../../rust/docs/day04.md), [Go](../../go/docs/day04.md), [Swift](../../swift/docs/day04.md),
[Kotlin](../../kotlin/docs/day04.md), [Python](../../python/docs/day04.md), [Elixir](../../elixir/docs/day04.md),
[Ruby](../../ruby/docs/day04.md), [Rattle](../../rattle/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A barcode is a line of six colours (`r o y g b v`), with `?` where the colour is illegible. A printer repeats a list of
instructions, one colour each, until the barcode is long enough. How short can the list be if every legible colour must
come out right? Part one: the sum over all lines. Part two: all lines joined are one barcode; the length of its list.

With `count` instructions the same one prints the positions `i`, `i + count`, `i + 2 · count`, …, so these must not
show two different legible colours. We look for the smallest such `count`.

- One barcode per line. Every character up to the space counts as a blank; blanks around a barcode and blank lines are
  ignored.
- Any other character is `Malformed`, and so is a blank inside a line, as in Go, Rattle, Swift and Kotlin. In Rust and
  Ruby it separates two barcodes.
- An input without barcodes is 0 in part one, an empty sum, and `NoAnswer` in part two.
- Neither answer exceeds the length of the input, so no number can leave the exact range.

## Solution

Both versions try 1, 2, … instructions and take the first count that suffices; one per position always does. There is no
smaller limit, as `rrr…rg` needs them all. They differ in the check, a function passed in:

- **Naive:** goes through the legible colours from left to right and notes the colour of each instruction in a `Dict`,
  until one contradicts it.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). It follows one instruction at a
  time through its repetitions and compares with the first legible colour. A wrong count usually fails within the first
  few instructions.
- **Best = reference:** both parts take about a millisecond.

Both checks are O(n · answer) at worst for n positions, the naive one with a further factor for the `Dict`. The parser
and the search are shared, so tests with fixed answers check those.

**The trap:** a `?` matches everything, but matching is not transitive. Comparing with the previous position accepts
`r?g` with one instruction. The first position will not do either if it is illegible, as in `?rg`.

**Long barcodes.** The worst case is quadratic, and the docs of the other ports mention no limit either. One line of
`rrr…rg`, one call of `solve`: 0.4–0.7 s for 12 500 colours, 1.4–2.4 s for 25 000, 6–7 s for 50 000, 11–13 s for
70 000. At that rate 100 000 colours need some 25 s (extrapolated, not run). A barcode of 50 000 random colours with 2 %
illegible took 0.3 s.

## What Elm brought

- **`String.slice i (i + 1)` reads a position directly**, as a JavaScript string has an index and the parser admits only
  characters of one unit. Beyond the end it gives `""`, so the three cases of the walk (end, illegible, legible) are
  the three branches of one `case`. A `List` has no index at all; for an `Array` see below.
- **A check that prepares something returns a function.** `canPrintNaive barcode` builds the list of legible colours and
  returns `\count -> …`, which the search calls for every count. When the check took both arguments at once, it built
  the list again for each count, and part two took 1.03 s instead of 74–78 ms.
- **All loops are direct tail calls** inside `if` and `case`, so a long barcode cannot overflow the stack.
- **`==` on two variables is a call of the generic `_Utils_eq`**, also for strings; only a comparison with a literal
  becomes `===`. Avoiding it gained nothing on the real input (below).

## Measurements

One warm call on the real input, parsing included, `scripts/aoc.js bench --one`, in turns, two runs or more each.
Node 26.15.1, Elm 0.19.3, Apple M4 Pro, load average 4.5 to 9.7 (other work running), so **provisional**:

| Version | Part one | Part two | First call (one / two) |
|---|---|---|---|
| naive | 2.04–2.18 ms¹ | 74–78 ms | 7–8 ms / 83–84 ms |
| **reference** | **1.14–1.21 ms** | **0.98–1.03 ms** | 5–14 ms / 4–6 ms |
| the parser alone | 790–875 µs | 804–849 µs | about 4 ms |

¹ One of the two runs did not become steady within 20 s.

Reading and checking the lines is thus about 70 % of part one and 80 % of part two.

The same sources through elm-optimize-level-2, in turns with the plain program: part one 739–792 µs against
1.20–1.21 ms, part two 632–666 µs against 986–991 µs, so about 1.5× faster.

## Rejected attempts

| Variant | Part one | Part two | `rrr…rg`, 25 000 colours² |
|---|---|---|---|
| **the reference** | **1.14–1.21 ms** | **0.98–1.03 ms** | **1.4–2.4 s** |
| `String.startsWith` in place of `==` | 1.16 ms | 1.06 ms | 2.1–2.6 s |
| `compare … == EQ` in place of `==` | 1.23 ms | 1.07 ms | 2.6–2.8 s |
| an `Array Char`, made once per barcode | 1.63–1.69 ms | 1.46–1.49 ms | 3.8–4.1 s |
| `String.contains` on `"roygbv?"` in the parser | 1.36–1.38 ms | 1.16–1.21 ms | the same search |

² Single calls of `solve`, whose spread is large. The two variants of `==` ran once on the real input.

- **`String.startsWith` and `compare`** were meant to avoid the generic `==`, but are not faster and read worse.
- **An `Array`** is a tree, so every access walks down some levels; it is slower everywhere.
- **`String.contains`** makes the parser's check shorter, but the whole part 1.1 to 1.2 times slower.

Not tried: comparing many positions at once with bit masks, as in Rust's best variant, and solving equal barcodes only
once, as in Ruby's. The search is the smaller share, so they could save little.

## Tests

`make test FILTER=day04`: the examples; single barcodes, among them the `?` traps; a list as long as a barcode of 2 202
colours; lines whose joining changes the answer; blank lines, `\r\n`, spaces and tabs; input without barcodes; malformed
characters, also blanks inside a line; 1 000 seeded random documents per part; the accepted answers. The random
documents print a short list, hide most of it and at times show a wrong colour, because independent random colours
nearly always need a list about as long as the barcode; a few contain a malformed character.

Checked by breaking the code:

- comparing with the previous position, or with the first one even if illegible: the `?` traps, the random documents,
  an example and an accepted answer fail; the first mistake leaves those of part two unnoticed;
- giving up after a fixed number of instructions or counts: only the test with the long list fails. A shorter list had
  missed one of these mistakes, so it got longer;
- no check of the characters, or joining the words of a line: the tests of malformed input fail.
