# Day 4: Perilous Pier (Elixir)

Solution: [`day04.ex`](../lib/aoc/day04.ex) · tests: [`day04_test.exs`](../test/aoc/day04_test.exs) · other languages:
[Rust](../../rust/docs/day04.md), [Go](../../go/docs/day04.md), [Swift](../../swift/docs/day04.md),
[Kotlin](../../kotlin/docs/day04.md), [Python](../../python/docs/day04.md), [Elm](../../elm/docs/day04.md),
[Ruby](../../ruby/docs/day04.md), [Rattle](../../rattle/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A barcode is a line of six colours (`r o y g b v`), with `?` where the colour is illegible. A printer repeats a list
of instructions, one colour each, until the barcode is long enough. How short can the list be if every legible colour
must come out right? Part one: the sum over all lines. Part two: all lines joined are one barcode; the length of its
list.

With `count` instructions the same one prints the positions `i`, `i + count`, `i + 2 * count`, …, so these must not
show two different legible colours. We look for the smallest such `count`; the length of the barcode always suffices.

- One barcode per line. Blanks around a line, blank lines and `\r\n` are ignored.
- Any other character is `:malformed`, also a blank inside a line. This follows Go, Rattle, Swift and Kotlin; in Rust
  and Ruby a blank separates barcodes.
- An input without barcodes is 0 in part one, an empty sum, and `:no_answer` in part two.
- As in Swift and Kotlin, a blank is every byte up to the space, and nothing else: U+00A0 is malformed.

## Solution

Both versions try 1, 2, … instructions and take the first number that suffices. There is no smaller limit than the
length of the barcode, as `rrr…rg` needs that many. They share the parser and this search, so tests with fixed answers
check those. The check differs:

- **Naive:** lays the barcode over a copy of itself, moved by `count`, then by `2 * count`, and so on. No two legible
  colours on top of each other may differ. This compares every pair of positions that share an instruction, so it
  needs no "first legible colour" and cannot make the mistake below.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). It follows one instruction at a
  time through its positions and stops at a legible colour that differs from the first legible one. A wrong number
  usually fails within the first few instructions.
- **Best = reference:** see the rejected attempts.

The reference is O(n · answer) at worst for n positions.

**The trap:** a `?` matches everything, but matching is not transitive. Comparing with the previous position accepts
`r?g` with one instruction, and comparing with the first position, legible or not, accepts `?rg` with one.

## What Elixir and the BEAM brought

- **A barcode stays a binary.** `:binary.at/2` reads a position in constant time; `String.at/2` would walk there.
- **Two binaries can be matched in step in one function head,** which makes the naive check three clauses long. The
  moved copy is a `binary_part/3`, which refers to the original instead of copying it.
- **The shape of the words is the check of a line:** `Text.lines_of_words/1` returns the words of each line, and
  `barcode/1` accepts exactly one.
- **`Enum.find/2` and `Enum.all?/2` over ranges** say "the first number for which every instruction …" and build no
  list. They call a function value for every step, which costs about a quarter of part one (below).
- **`Enum.find/2` returns `nil` where nothing fits.** That cannot happen here: a barcode is never empty, and its own
  length suffices.

## Measurements

One warm call on the real input, parsing included. Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average 6 to 9 (other
work running), so **provisional**. The versions ran in turns:

| Version | Part one | Part two |
|---|---|---|
| naive | 1.67–1.88 ms | 1.92–2.05 ms |
| **reference** | **1.18–1.33 ms** | **0.87–0.93 ms** |
| the parser alone | 0.47–0.49 ms | 0.47–0.49 ms |

Parsing is thus about 40 % of part one and half of part two. The first call of the reference took 3 to 7.5 ms, which
includes loading the code.

At worst it is slow: for `rrr…rg` with 50 001 colours one call of the reference took 8.9 s, and 11.5 s of the naive
version (one run each). No limit refuses such an input; the docs of the other ports mention none either.

## Rejected attempts

Variants of the reference, two or more runs each in turns with it:

| Variant | Part one | Part two |
|---|---|---|
| matching `<<_::binary-size(^position), colour, _::binary>>` instead of `:binary.at/2` | 1.09–1.10 ms | 0.71 ms |
| walking on in the rest of the binary, skipping `count - 1` bytes each time | 1.06–1.09 ms | 0.72 ms |
| explicit recursion instead of `Enum.find/2` and `Enum.all?/2` | 0.89–0.91 ms | 0.88–0.91 ms |
| splitting a line into words only if it is not made of colours alone | 1.08–1.15 ms | 0.71 ms |
| solving each distinct barcode once, with `Enum.frequencies/1` | 1.62–1.65 ms | – |
| the first, third and fourth together | 0.67–0.70 ms | 0.53–0.56 ms |

- **No single change reaches 1.5×.** The three together make part one about 1.7 times faster. That would meet the rule
  for a best variant, but only just: the reference is barely over a millisecond, and half a millisecond is not worth a
  second parser and a second search next to the readable one.
- **Solving equal barcodes once** pays off in Ruby, but is slower here. The likely reason is that hashing a barcode
  costs more than solving one so short; this was not profiled.
- **The first naive version** collected the distances between all pairs of different legible colours in a `MapSet`.
  It gave the accepted answers too, but part two took 2.6 s.

Not tried: bit planes that compare all shifts at once, as in Rust's best variant.

## Tests

`make test FILTER=day04`: the examples of both parts; single barcodes, among them the `?` traps; a list as long as a
barcode of 1 501 colours; lines whose joining changes the answer; blank lines, `\r\n`, spaces and tabs; input without
barcodes; malformed characters, also a blank or a `\r` inside a line and invalid UTF-8; 1 500 seeded random documents
on which both versions agree; the accepted answers. The random documents print a short list, hide a part of it and at
times show a wrong colour, because independent random colours nearly always need a list about as long as the barcode.

Checked by breaking the reference:

- comparing with the previous position: the `?` traps, the single barcodes, the examples, the joined lines, the blanks,
  the random documents and the accepted answers fail;
- trying only numbers that divide the length of the barcode: the `?` traps, the single barcodes, the examples, the
  random documents and the accepted answers fail.
