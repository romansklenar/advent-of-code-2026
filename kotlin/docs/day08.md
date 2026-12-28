# Day 8: Word Pass (Kotlin)

Solution: [`Day08.kt`](../src/commonMain/kotlin/aoc/day08/Day08.kt) · tests:
[`Day08Test.kt`](../src/commonTest/kotlin/aoc/day08/Day08Test.kt) · other languages:
[Rust](../../rust/docs/day08.md), [Go](../../go/docs/day08.md), [Swift](../../swift/docs/day08.md),
[Python](../../python/docs/day08.md), [Elixir](../../elixir/docs/day08.md),
[Elm](../../elm/docs/day08.md), [Ruby](../../ruby/docs/day08.md),
[Rattle](../../rattle/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input gives a seed of a few letters, the start of a password (counted from 1) and its length. The seed grows in
steps: step N takes the N letters that begin at the Nth and appends them in reverse order. The password is that part
of the extended string. Part two adds 10¹⁴ to the start, so the string can no longer be stored.

The contract is mostly the one of the other ports; Ruby has no upper limits, and Go also reads `Seed:abc` without the
space and refuses an empty password that starts beyond 2⁶⁰:

- three lines, in any order: a missing, repeated or unknown one is malformed, and so is an empty input;
- a start below 1, a length below 0 or a number that does not fit a `Long`: malformed;
- a password of length 0 is `""`, wherever it starts;
- a password of more than 2²⁰ letters or ending beyond position 2⁶⁰: unsupported;
- a seed of one letter grows to two and stops, as step 2 would need a third: no answer for a password beyond them.
  The limits are checked first, so one beyond 2⁶⁰ is unsupported.

**The ports differ in the seeds they accept.** Here it is the letters a to z in both cases, as in Go and Swift: the
puzzle says only "letters", and the case makes no difference to the algorithm. Rust and Rattle take lower case only,
Ruby any word characters.

## Solution

After step N the string has `s + N(N + 1)/2` letters, with `s` the length of the seed. The k-th letter that step N
appended is a copy of the one at position `2N − k`. From position p that leads back to about `2√(2p)`, so a handful of
jumps goes from 10¹⁴ into the seed.

All versions share the parser, which also checks the limits.

- **Naive, part one:** builds the string and cuts the password out. It refuses a password ending beyond 2²² before it
  builds anything.
- **Naive, part two:** builds the string too, but only as far as the letters that were copied into the password, about
  2.8 · 10⁷. It finds them with a single jump per letter, adding up the lengths step by step instead of searching. So
  only that one jump relies on index arithmetic, and all the others are checked against a string really built. It
  refuses a password ending beyond 2⁴⁷.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Traces each letter on its own;
  an integer binary search over the steps 1 to 2³¹ finds the one that wrote it.
- **Best = reference:** both parts take microseconds.

## What Kotlin and the JVM brought

- **`*` wraps around silently**, and the binary search multiplies step numbers. The limit of 2⁶⁰ is what makes the
  plain operators safe: at step 2³¹ the product is about 2⁶². Only the two sums made from the input, start + 10¹⁴ and
  start + length, need `plusExact`.
- **A `LongRange` is the password's place:** the empty password is `LongRange.EMPTY` and needs no special case in any
  version.
- **`isLetter()` accepts the letters of every script**, so the seed is checked with `in 'a'..'z'`.
- **`associate` keeps the last of two equal keys without a word.** Counting the lines catches it: three lines with all
  three labels cannot contain a repeated or an unknown one.
- **`buildString`** reads like the rule and is no slower than `map` and `joinToString` (below).

## Measurements

One warm call on the real input, parsing included, two runs in turns. Kotlin 2.5.0, JDK 25, Apple M4 Pro, load average
3.5 to 3.9 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 1.4 µs | 16–17 ms | 5–6 ms / 37–39 ms |
| **reference** | **2.0 µs** | **3.2–3.3 µs** | 5 ms |

In part one the string stays short, and building it is cheaper than tracing.

The variants below ran in turns with the reference, part two, three rounds, load average 4.1 to 6.1:

| Variant of the reference | Time | Against the reference |
|---|---|---|
| **the reference itself** | **3.2–3.3 µs** | |
| the step from a square root | 0.90–0.92 µs | 3.5× faster |
| whole runs of letters instead of single ones | 1.3–1.4 µs | 2.4× faster |
| `map { … }.joinToString("")` instead of `buildString` | 3.4 µs | 1.05× slower |

## Rejected attempts

- **The step from a square root** (`sqrt(2.0 * n)`, then corrected up or down in integers) replaces the 31 halvings.
  It is the fastest, but it needs floating point and an argument why the correction is right, to save two microseconds.
- **Tracing whole runs:** neighbouring letters written by one step were neighbours before, so one search serves them
  all. More code, a recursion, and also only microseconds.

Neither is a best variant: the reference is far below the millisecond from which this port tunes.

## Tests

`make test FILTER=Day08Test` (about a second): the example and its first steps; all of the first 5 000 letters for
four seeds; far passwords across the border of two steps; seeds of one letter; empty passwords; the order of lines,
`\r\n` and blank lines; malformed lines, seeds and numbers; the longest and the farthest password allowed, and one
letter more; sums beyond `Long`; 500 random passwords for part one and 10 for part two; the accepted answers. The
letters at the limit of 2⁶⁰, which both naive versions refuse, were computed with a separate Python script.

Checked by breaking the code:

- the letters copied without reversing them: nine tests fail;
- the limit of 2⁶⁰ off by one: only the test of the limits fails;
- a plain `+` for the end of the password: only the test of the limits fails;
- `isLetter()` for the seed: only the test of the seed's letters fails.
