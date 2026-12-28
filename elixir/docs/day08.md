# Day 8: Word Pass (Elixir)

Solution: [`day08.ex`](../lib/aoc/day08.ex) · tests: [`day08_test.exs`](../test/aoc/day08_test.exs) · other languages:
[Rust](../../rust/docs/day08.md), [Go](../../go/docs/day08.md), [Swift](../../swift/docs/day08.md),
[Kotlin](../../kotlin/docs/day08.md), [Python](../../python/docs/day08.md), [Elm](../../elm/docs/day08.md),
[Ruby](../../ruby/docs/day08.md), [Rattle](../../rattle/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input gives a seed of a few letters, the start of a password (counted from 1) and its length. The seed grows in
steps: step N takes the N letters that begin at the Nth and appends them in reverse order. The password is that part of
the grown string. Part two adds 10¹⁴ to the start, so the string can no longer be stored.

The contract is the one of Swift and Kotlin, except for the number range:

- three lines, in any order: a missing, repeated or unknown one is `:malformed`, and so is an empty input;
- a seed with anything but the letters a to z in either case, a start below 1 (before the 10¹⁴ are added) or a length
  below 0: `:malformed`. Go accepts the same seeds, Rust and Rattle lower case only, Ruby any word characters;
- a password of length 0 is `""`, wherever it starts;
- a password of more than 2²⁰ letters: `:unsupported`, as it is held in memory. So is one whose length times the square
  of the digits of its start is beyond 2²⁸, which would take more than a few seconds;
- a seed of one letter grows to two and stops, as step 2 would need a third: `:no_answer` for a password beyond them.
  The length is checked first.

**Difference from the other ports:** a password may start far beyond 64 bits, as integers are exact. Rust, Go, Swift,
Kotlin and Rattle refuse one that ends beyond position 2⁶⁰; Ruby is exact too.

## Solution

After step N the string has `s + N(N + 1)/2` letters, with `s` the length of the seed. The nth letter that step N
appended is a copy of the one at position `2N − n`. From position p that leads back to about `2√(2p)`, so a handful of
jumps goes from 10¹⁴ into the seed.

All versions share the parser, which also checks the contract, so the naive ones never meet a seed that cannot grow.

- **Naive, part one:** builds the string and reads the password from it. It refuses a password ending beyond 2²²
  before it builds anything.
- **Naive, part two:** builds the string too, but only as far as the letters that were copied into the password, about
  2.8 · 10⁷. It finds those with one jump per letter, going through the steps one by one instead of searching. It
  shares only `source/2`, the arithmetic of the jump, with the reference; part one checks that against a string really
  built. It refuses a password ending beyond 2⁴⁷ or longer than 64 letters.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Traces each letter on its own; an
  integer binary search finds the step that appended it. O(length · log start) comparisons.
- **Best = reference:** both parts take microseconds.

## What Elixir and the BEAM brought

- **The upper bound of the search is the number itself.** N steps append at least N letters, so the nth appended letter
  comes from step n at the latest. Swift and Kotlin search 1 to 2³¹, which their limit of 2⁶⁰ makes sufficient and safe
  from overflow. Here the argument is not needed.
- **Sorting the lines is the parser.** `Enum.sort/1` puts the three lists of words into one known order, and a single
  pattern then rejects a missing, repeated or unknown line.
- **A comprehension with `into: ""`** builds the password letter by letter, and an empty range needs no special case.
- **A wrong jump need not crash.** With one letter as the seed, position 3 would be a copy of itself and the recursion
  would never end, in constant memory. The parser refuses such a password before any version starts.

## Measurements

One warm call on the real input, parsing included. Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average 6 to 9 (other
work running), so **provisional**. The reference ran in two rounds, the naive versions once:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 20 µs | 440 ms | 0.6 ms / 418 ms |
| **reference** | **8.5–8.6 µs** | **22–23 µs** | 0.7–1.1 ms |

Other sizes, one to three calls each with `:timer.tc`, so only the order of magnitude counts:

| Password | Time |
|---|---|
| 10 letters at a position of 40 digits | 0.2 ms |
| 10 letters at a position of 1 000 digits | 62 ms |
| 1 letter at a position of 10 000 digits | 2 s |
| 2²⁰ letters at 10¹⁴ | 1.1–1.3 s |
| the longest password allowed at 10⁴⁰, at 10⁹⁹⁹ | 3 s, 1.7 s |
| 1 letter at 10¹⁶⁰⁰⁰, near the limit | 5.6 s |

A letter takes a number of steps with the digits of the start, and each step multiplies numbers of that many digits.
At first only the length was limited, and 2²⁰ letters at 10⁴⁰ took about 20 s.

## Rejected attempts

**Doubling the upper bound** from 1 until it is large enough, in alternating runs with the reference:

| Upper bound of the search | Part one | Part two |
|---|---|---|
| **the number itself** | **8.5–8.6 µs** | **22–23 µs** |
| doubled from 1 | 8.9 µs | 13–14 µs |

It takes about as many comparisons, but in part two it is 1.6× faster. The likely reason is that its products stay
below 60 bits, while the first halvings from 10¹⁴ multiply numbers whose product does not; this was not profiled. One
more function to save 9 µs is not worth it.

Not tried: the step from an integer square root, and tracing whole runs of the password instead of single letters. Other
ports measured both as faster, also by microseconds only.

## Tests

`make test FILTER=day08` (about 2 s): the example; the first 5 000 letters of four seeds; passwords inside the seed;
upper case; seeds of one letter; empty passwords; the order of lines, blanks and signs; malformed lines, seeds and
numbers; the longest password and one letter more, also at far positions; the refusals of the naive versions; positions
of 18 to 100 digits and the borders of far steps, against a second tracer in the test that uses an exact square root;
500 random passwords for part one and 3 for part two; the accepted answers.

Checked by breaking the code:

- the letters copied without reversing them: nine tests fail;
- the search one step too far (`>` for `>=`): the tracing no longer ends. Tests timed out or failed, and the run was cut
  short after four of them;
- the limit of 2²⁰ off by one: only the test of the longest password fails. At first none did, as both versions
  share the parser and agreed on the refusal;
- lower case only: only the test of upper case fails;
- a start of 0 allowed: only the test of malformed input fails.
