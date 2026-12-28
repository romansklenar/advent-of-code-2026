# Day 8: Word Pass (Elm)

Solution: [`Day08.elm`](../src/Day08.elm) · tests: [`Day08Test.elm`](../tests/Day08Test.elm) · other languages:
[Rust](../../rust/docs/day08.md), [Go](../../go/docs/day08.md), [Swift](../../swift/docs/day08.md),
[Kotlin](../../kotlin/docs/day08.md), [Python](../../python/docs/day08.md), [Elixir](../../elixir/docs/day08.md),
[Ruby](../../ruby/docs/day08.md), [Rattle](../../rattle/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input gives a seed of a few letters, the start of a password (counted from 1) and its length. The seed grows in
steps: step N takes the N letters that begin at the Nth and appends them in reverse order. The password is that part of
the extended string. Part two adds 10¹⁴ to the start, so the string can no longer be stored.

The contract is the one of Swift and Kotlin, except for the range of numbers:

- three lines, in any order: a missing, repeated or unknown one is `Malformed`, and so is an empty input;
- the seed consists of the ASCII letters in both cases, as in Go, Swift and Kotlin; anything else is `Malformed`;
- a start below 1, a length below 0 or a number beyond 2⁵³ − 1: `Malformed`;
- a password of length 0 is `""`, wherever it starts, even if the start of part two would leave the range;
- a password of more than 2²⁰ letters, or one that ends beyond position 2⁵³ − 1: `Unsupported`. The other ports go up
  to 2⁶⁰; Ruby and Python have no limit for the position, Elixir one far beyond;
- a seed of one letter grows to two and stops, as step 2 would need a third: `NoAnswer` for a password beyond them. The
  limits are checked first.

## Solution

After step N the string has `s + N(N + 1)/2` letters, with `s` the length of the seed. The k-th letter that step N
appended is a copy of the one at position `2N − k`. From position p that leads back to about `2√(2p)`, so a handful of
jumps goes from 10¹⁴ into the seed. All versions share the parser, which also checks the limits.

- **Naive, part one:** builds the string and cuts the password out. It refuses a password that ends beyond 2²⁰ before it
  builds anything.
- **Naive, part two:** the same jumps as the reference, but it finds the step by walking through all of them from the
  first one, about 1.4 · 10⁷ for each letter. It refuses more than 64 letters or an end beyond 2⁴⁷ before it walks. It
  shares the jump itself with the reference, so the built string of part one and fixed answers check that.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Traces each letter on its own; an
  integer binary search over the steps 1 to 2²⁷ finds the one that wrote it.
- **Best = reference:** both parts take microseconds.

**Why the search never leaves the exact range.** Other ports search up to step 2³¹, whose products need 62 bits. Here
2²⁷ steps are enough, as they append more than 2⁵³ letters. Three details make every position up to 2⁵³ − 1 work with
plain operators, without a check that could refuse a step only the search tries:

- the search never tries its upper bound, so the largest step is 2²⁷ − 1, with a sum of 2⁵³ − 2²⁶;
- `N(N + 1)` alone would reach 2⁵⁴, so the even one of the two factors is halved before the multiplication. That also
  keeps `//`, which works in 32 bits, on small numbers;
- the length of the seed is subtracted from the position instead of added to the sum.

Only the two sums made from the input, start + 10¹⁴ and start + length, use `Checked.add`.

## What Elm brought

- **Sorting the lines** makes one `case` pattern the whole format: `List.sort` takes lists of words, and exactly three
  lines with the right labels match. A missing, repeated or unknown line falls into `_`.
- **Functions as arguments:** `trace` takes the function that finds a step, so the two versions of part two differ in
  nothing else.
- **`Char.isAlpha` knows only ASCII**, unlike Kotlin's `isLetter()`, so it is the right check for the seed.
- **Comparing two variables is slow.** For `a <= b` the compiler writes a call of the generic `_Utils_cmp`, also for two
  `Int`s; only a comparison with a literal becomes JavaScript's own. Writing the walk with `rest <= 0` instead of
  `appended <= step` took the naive part two from 894–896 ms to 145–146 ms (not run in turns).
- **A wrong rule for the one-letter seed is an endless loop**, not a crash: position 3 would be a copy of itself, and a
  tail call never overflows the stack. The parser therefore refuses it before any version starts.

## Measurements

One warm call on the real input, parsing included, `scripts/aoc.js bench --one`, two runs in turns. Node 26.15.1, Elm
0.19.3, Apple M4 Pro, load average 4.5 to 5.8 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 20 µs | 145–146 ms | 0.5–0.7 ms / 147–150 ms |
| **reference** | **15.7–15.8 µs** | **25.3–25.4 µs** | 0.7–0.9 ms |

Made-up inputs at the limits, one run each: the reference on 2²⁰ letters takes 1.2 s from position 1 and 2.3 s near the
end of the exact range, and 0.75 s there with a seed of 100 000 letters (not steady). The naive part one takes 40 ms for
a password that ends near 2²⁰, the naive part two 0.69 s for 64 letters that end near 2⁴⁷.

In a profile of the reference (part two, warm-up included) 37 % of the samples are in `_Utils_cmp`.

## Rejected attempts

| Variant of the reference | Part one | Part two | Against the reference |
|---|---|---|---|
| **the reference itself** | **15.3–15.9 µs** | **24.4–25.1 µs** | |
| `appendedAfter middle - appended >= 0` in the search | 11.1–11.4 µs | 16.5–16.7 µs | 1.4 to 1.5× faster |

The comparison with a literal helps here too (two runs in turns, load average 5.6), but it reads worse and saves
microseconds. The naive walk has it, because there it saves most of a second in each run of the tests.

Not tried: the step from a square root and tracing whole runs of letters. In Kotlin they were 3.5× and 2.4× faster, but
the reference is far below the 10 ms from which this port tunes.

## Tests

`make test FILTER=day08` (0.6 s): the examples and the string after eleven steps; the first 5 000 letters for three
seeds against the built string; far passwords across the border of two steps, also the last border in the exact range;
seeds of one letter; empty passwords; the order of lines, blank lines, tabs and `\r\n`; malformed lines, seeds and
numbers; the longest and the farthest password in both parts, and one letter more; 500 random passwords for part one and
20 for part two; the accepted answers. The letters of far passwords, which the naive versions refuse, were computed
with a separate Python script.

Checked by breaking the code:

- a jump one position too short: 14 tests and the accepted answers fail;
- the binary search one step too low: 13 tests and the accepted answers fail;
- `maxStep` halved to 2²⁶: only the last border and the two farthest passwords fail;
- a plain `+` for the end of the password: only the two tests with one letter more fail;
- the one-letter rule off by one, or a product before the halving with `//`: the test run does not end (stopped after
  60 s). In the first case a letter leads back to itself; for the second the same is only a guess.
