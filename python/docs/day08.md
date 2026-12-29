# Day 8: Word Pass (Python)

Solution: [`aoc/day08.py`](../aoc/day08.py) · tests: [`tests/test_day08.py`](../tests/test_day08.py) · other
languages: [Rust](../../rust/docs/day08.md), [Go](../../go/docs/day08.md), [Swift](../../swift/docs/day08.md),
[Kotlin](../../kotlin/docs/day08.md), [Elixir](../../elixir/docs/day08.md), [Elm](../../elm/docs/day08.md),
[Ruby](../../ruby/docs/day08.md), [Rattle](../../rattle/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input gives a seed of a few letters, the start of a password (counted from 1) and its length. The seed grows in
steps: step n takes the n letters that begin at the n-th one and appends them in reverse order. The password is that
part of the grown string. Part two adds 10¹⁴ to the start, so the string can no longer be stored.

Contract, checked in this order:

- three lines in any order, with blank lines and `\r\n` allowed. A missing, repeated or unknown line, also an empty
  input: `Malformed`;
- a number may have a sign and leading zeros (`+2`, `03`). `Seed:abc` without the blank is `Malformed` (Go reads it);
- a seed with anything but the letters a to z in either case, a start below 1 or a length below 0: `Malformed`;
- a password of more than 2²⁰ letters: `Unsupported`;
- a seed of one letter grows to two and stops, as step 2 would need a third. A password beyond them: `NoAnswer`;
- a password of length 0 is `""`, wherever it starts.

**Upper-case seeds are accepted,** as in Go, Swift and Kotlin: the puzzle says only "letters", and the case makes no
difference to the algorithm. Rust and Rattle take lower case only, Ruby any word characters.

**The position has no limit.** Rust, Go, Swift, Kotlin and Rattle refuse a password ending beyond position 2⁶⁰ as
unsupported, so that their 64-bit arithmetic is safe. Python goes on, as Ruby does. So a one-letter seed with a position
beyond 2⁶⁰ is `NoAnswer` here, but unsupported in Kotlin, which checks its limits first.

## Solution

After step n the string has `s + n(n + 1)/2` letters, with `s` the length of the seed. The k-th letter that step n
appended is a copy of the one at position `2n − k`. From position p that leads back to about `2√(2p)`, so a handful of
jumps goes from 10¹⁴ into the seed. All versions share the parser.

- **Naive, part one:** builds the string in a `bytearray` and reads the letters from it. It refuses a string of more than
  2²⁵ letters before it lists a position or builds anything.
- **Naive, part two:** goes a single copy back for each letter, which leads to positions of about 2.8 · 10⁷, and
  reads those from a string really built that far. The step of that one copy comes from `math.isqrt`, so it shares neither
  the binary search nor the repeated jumps with the reference. It has the same limit, so it refuses a password that
  ends beyond a position of about 1.4 · 10¹⁴, also before any work.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Traces each letter on its own; an
  integer binary search finds the step that wrote it. Its upper bound comes from the number of bits of the position, as
  in Ruby; Go, Swift and Kotlin search up to 2³¹. O(length · log start) halvings.
- **Best = reference:** both parts take far less than 10 ms.

## What Python brought

- **`match` on the sorted lines is the whole parser:** one pattern accepts every order and refuses missing, repeated and
  unknown lines.
- **A `range` is the password's place,** also with ends beyond 64 bits, and an empty password is an empty range. Only
  its `len()` fails there, for a range of more than 2⁶³ − 1 numbers.
- **`bisect_left(range(…), …, key=…)` is a trap.** It looks like the binary search ready-made, but raises
  `OverflowError` when the range is longer than 2⁶³ − 1. The search is therefore written out.
- **A slice past the end is cut short without a word,** so with a one-letter seed the naive version would copy fewer
  letters than the step asks for. In the reference position 3 would be a copy of itself, an endless loop. The parser
  refuses both.
- **`str +=` in a loop is fast or slow depending on a line elsewhere.** CPython appends in place only to a plain local
  variable, and a generator expression that reads the string later makes it a closure variable. Then every step copies
  all of it: 5.6–7.2 s instead of 0.03 s for 2.8 · 10⁷ letters. A `bytearray` always appends in place.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 35.02 µs | 31.20 µs |
| two | **reference** | 159.84 µs | 138.89 µs |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `make bench DAYS=8`, one run. Python 3.15, JIT off, Apple M4 Pro,
load average 7.9 to 8.0 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 9.1 µs | 7.97 ms | 32 µs / 7.3 ms |
| **reference** | **24 µs** | **88 µs** | 44 µs / 113 µs |

In part one the string stays short, and building it is cheaper than tracing.
Variants of part two, run in turns with the reference, two rounds, load average 7.7 to 7.9:

| Variant of the reference | Time | Against the reference |
|---|---|---|
| **the reference itself** | **85 µs** | |
| the step from `math.isqrt` | 12.5–12.6 µs | 6.8× faster |
| whole runs of letters instead of single ones | 12.3–12.4 µs | 6.9× faster |
| parsing alone (one round) | 1.3 µs | |

So nearly all of the time is the binary search. Large inputs, one call each, two runs: 2¹⁶ letters of part two take
0.35–0.38 s, 16 letters at position 10³⁰⁰ 6 ms, one letter at 10⁴⁰⁰⁰ 0.14–0.17 s. The longest password allowed would
take about 6 s (extrapolated, not run), and longer still at a position of hundreds of digits.

## Rejected attempts

- **The step from `math.isqrt`** is exact for any size and shorter than the search, but not the shared algorithm, and
  as a best variant it would save microseconds. The naive part two uses it as an independent check.
- **Tracing whole runs:** neighbouring letters written by one step were neighbours before, so one search serves them all.
  It needs a recursion and more code, also for microseconds.

## Tests

`make test FILTER=day08` (0.3 s): the example and the first steps; passwords inside the seed; every letter of the strings
that four seeds grow in 100 steps; the borders of two far steps; positions up to 800 digits, compared with the letters
they were copied from; one-letter seeds; empty passwords; the order of lines, blanks and `\r\n`; malformed lines, seeds
and numbers; the longest password; the refusals of the naive versions; 500 random passwords for part one and 20 for part
two, which reach both answers and `NoAnswer`; the accepted answers.

Checked by breaking the code:

- the letters copied without reversing them, in the reference: seven tests fail, in the naive version: five;
- the jump off by one: ten tests fail; the binary search one step late: an endless loop;
- the upper bound of the search halved: eight tests fail;
- positions cut to 64 bits: only the test of positions beyond 64 bits fails;
- `isalpha()` alone, the limit of 2²⁰ or the one-letter limit off by one: only the test of that rule fails.
