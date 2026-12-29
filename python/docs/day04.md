# Day 4: Perilous Pier (Python)

Solution: [`aoc/day04.py`](../aoc/day04.py) · tests: [`tests/test_day04.py`](../tests/test_day04.py) · other
languages: [Rust](../../rust/docs/day04.md), [Go](../../go/docs/day04.md), [Swift](../../swift/docs/day04.md),
[Kotlin](../../kotlin/docs/day04.md), [Elixir](../../elixir/docs/day04.md), [Elm](../../elm/docs/day04.md),
[Ruby](../../ruby/docs/day04.md), [Rattle](../../rattle/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A barcode is a line of six colours (`r o y g b v`), with `?` where the colour is illegible. A printer repeats a list of
colours until the barcode is long enough. How short can the list be if every legible colour must come out right? Part
one: the sum over all lines. Part two: all lines joined are one barcode; the length of its list.

With a list of length `p`, one instruction prints the positions `i`, `i + p`, `i + 2p`, …, so these must not show two
different legible colours. We look for the smallest such `p`.

- One barcode per line. Blanks around it, blank lines and `\r\n` are ignored.
- Any other character is `Malformed`, also a blank inside a line, as in Go, Swift, Kotlin and Rattle. In Rust and Ruby it
  separates two barcodes.
- An input without barcodes is 0 in part one, an empty sum, and `NoAnswer` in part two.

`Unsupported` never happens, and no number here comes near 64 bits.

## Solution

Both versions try the lengths 1, 2, … and take the first that can print the barcode; one instruction per position always
can. There is no smaller limit, as `rrr…rg` needs them all. They differ in the check, a function passed in:

- **Naive:** reads the barcode from left to right and notes in a dictionary which colour each instruction must have,
  until a legible colour contradicts it.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md), one instruction at a time. The
  slice `barcode[first::length]` is everything it prints, and the set of that slice without `?` may hold one colour at
  most. That is the same condition as comparing with the first legible colour. The only difference: it reads the slice to
  its end, where the other ports stop at the conflict. Both stop at the first instruction that has one.
- **Best = reference:** both parts take less than 10 ms.

Both checks are O(n · p) at worst for n positions and answer p. The parser and the search are shared, so tests with
fixed answers check those.

**The trap:** a `?` matches everything, but matching is not transitive. Comparing with the previous position accepts
`r?g` with one instruction; comparing with the first position, legible or not, accepts `?rg` with one.

## What Python brought

- **A slice with a step is the whole idea of the day:** everything one instruction prints, without index arithmetic. The
  check is one line, and a set cannot fall into the trap above.
- **Short is not fastest.** Slice and set run in C, but a loop over the positions that stops at the conflict is still
  1.5 to 1.6 times faster (below). The likely reason, not profiled: most conflicts show up after a few positions, and
  each instruction pays for a generator step, a slice and two sets.
- **`next(…)` without a default** raises `StopIteration` when nothing fits, which would be a crash. Only an empty barcode
  can cause it: the parser returns none, and part two refuses an input without barcodes.
- **`[barcode for [barcode] in lines]`** unpacks the lines and would fail loudly if one had two words.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 10.11 ms | 10.09 ms |
| two | **reference** | 5.06 ms | 4.97 ms |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `make bench DAYS=4`, one run. Python 3.15, JIT off, Apple M4 Pro,
load average 5.4 to 5.6 (other work running), so **provisional**:

| Version | Part one | Part two | First call (part one, two) |
|---|---|---|---|
| naive | 4.56 ms | 52.7 ms | 4.9 ms, 51.7 ms |
| **reference** | **5.21 ms** | **2.73 ms** | 5.4 ms, 3.0 ms |

On the short barcodes of part one the naive check is a little faster. On the long one it is 19 times slower: it finds a
contradiction only after at least `p` positions.

Variants, run in turns with the reference, two rounds, load average 6.3 to 7.5:

| Variant of the reference | Part one | Part two |
|---|---|---|
| **the reference itself** | **5.10–5.30 ms** | **2.76–2.97 ms** |
| a loop that compares with the first legible colour | 3.23–3.30 ms | 1.81–1.83 ms |
| the same sets in a `for` loop instead of `all(…)` | 3.98–4.17 ms | 2.30–2.50 ms |
| `set(…) \| {"?"}` with at most two elements | 5.26–5.50 ms | 2.54–3.04 ms |
| equal barcodes solved once, with a `Counter` | 4.09–4.34 ms | – |
| parsing alone | 0.88–0.89 ms | not measured |

Parsing is thus only about a sixth of part one. In Go, Swift and Kotlin it is the larger share.

## Rejected attempts

- **The loop with the first legible colour** is the literal form of the shared algorithm and the fastest variant, but
  takes ten lines with nested loops and conditions instead of one. Parts under 10 ms are not tuned. It also wins on
  `rrr…rg` with 5 001 positions, the worst case: 0.36 s against 0.60 s (a single call each).
- **A `for` loop instead of `all(…)`** saves the generator, up to a quarter of the time, for four lines instead of one.
- **`| {"?"}`** makes no clear difference and needs an explanation.
- **Solving equal barcodes once** saves about a fifth of part one, is work the other ports do not skip, and does nothing
  for part two.

Not tried: bit planes that compare all shifts at once, as in Rust's best variant.

## Tests

`make test FILTER=day04`: the examples of both parts; single barcodes, among them the `?` traps; a list as long as a
barcode of 1 201 colours; lines whose joining changes the answer; input without barcodes; blanks around a barcode;
malformed characters, also blanks inside a line and blanks of other scripts; 1 000 seeded random documents on which both
versions agree and which reach answers, `NoAnswer` and `Malformed`; the accepted answers. The random documents print a
short list, hide a part of it and at times show a wrong colour, because independent random colours nearly always need a
list about as long as the barcode.

Checked by breaking the code:

- the reference compares with the previous position, or with the first one even if illegible: the `?` traps, the
  examples, the single barcodes, the random documents and the accepted answers fail;
- the search gives up at 1 000: the test with the long list fails;
- blanks inside a line separate barcodes, or the colours are not checked: the test of malformed input fails;
- part two does not check for an empty input: the tests without barcodes and the random documents fail.
