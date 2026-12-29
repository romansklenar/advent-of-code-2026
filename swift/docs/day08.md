# Day 8: Word Pass (Swift)

Solution: [`Day08.swift`](../Sources/AdventOfCode/Day08/Day08.swift) · tests:
[`Day08Tests.swift`](../Tests/AdventOfCodeTests/Day08Tests.swift) · other languages:
[Rust](../../rust/docs/day08.md), [Go](../../go/docs/day08.md),
[Kotlin](../../kotlin/docs/day08.md), [Python](../../python/docs/day08.md),
[Elixir](../../elixir/docs/day08.md), [Elm](../../elm/docs/day08.md),
[Ruby](../../ruby/docs/day08.md), [Rattle](../../rattle/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input gives a seed of a few letters, a password start (counted from 1) and a password length.
The seed grows in steps: step N takes the N letters that begin at the Nth one and appends them in
reverse order. The password is the given slice of the grown string. Part two adds 10¹⁴ to the
start, so the string can no longer be stored.

Contract:

- a missing, repeated or unknown line, a seed with anything but ASCII letters, a start below 1, a
  length below 0 or a number that does not fit an `Int`: `malformed`. So is an empty input,
  because the seed is required. The lines may come in any order;
- a length of 0: the password `""`, whatever the start;
- a one-letter seed grows to two letters and stops, because step 2 would need a third one. A
  password that reaches further has `noAnswer`. From two letters on, the string grows forever;
- a password longer than 2²⁰ letters or ending beyond position 2⁶⁰: `unsupported`.

## Solution

After step N the string has `s + N(N + 1)/2` letters (`s` = seed length). The k-th letter that step N
appended is a copy of the one at position `2N − k`. That position is only about `2√(2p)` for a letter
at position p, so a few jumps lead from 10¹⁴ back into the seed.

- **Naive, part one:** build the string and cut the password out. It refuses to build more than 2²²
  letters.
- **Naive, part two:** the same jumps back, but the step is found by walking through all the steps
  from the first one, about 1.4 · 10⁷ of them for each letter. It refuses a password longer than 64
  letters or ending beyond position 2⁴⁸, before any walking.
- **Reference, both parts:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md).
  Trace each letter on its own (`letter(at:seed:)`) and find its step by an integer binary search
  over 1…2³¹. O(length · log log start) jumps of 31 halvings each.
- **Best = reference:** both parts take microseconds.

The 2⁶⁰ limit is what makes the plain `+` and `*` safe in `lengthAfter`: at step 2³¹ the product is
about 2⁶². The two sums made from input values (start + 10¹⁴, start + length) use `adding`.

## What Swift brought

- **A `Range<Int>` as the parser's result.** The parser returns the seed and the positions of the
  password; the reference is then `positions.map { letter(at: $0, …) }`, and an empty password is an
  empty range that needs no special case there.
- **`string += string[a..<b].reversed()`** is the puzzle's step in one line. Reading and appending
  the same array is safe: the slice keeps the old storage alive. That may copy the array at each step,
  which does not matter in an oracle.
- **A bad index traps** and stops the whole test process, instead of failing one test. The one-letter
  seed is therefore refused in the parser, before either version can read past its end. In the
  reference it would be an endless loop: position 3 would be a copy of itself.
- **Letters are bytes.** The seed is checked to be ASCII, so indexing `[UInt8]` is exact, while
  indexing a `String` is O(n). `String(decoding:as:)` makes the answer at the end.
- **Words instead of trimming.** The standard library has no `trim` (it is in Foundation). Splitting
  each line into words and joining all but the last one gives the label, and copes with `\r\n`.

## Measurements

One call on the real input, parsing included, `bench 8`, two runs. Swift 6.4, Apple M4 Pro, load
average about 17 (other agents building), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive | 4.9–5.1 µs | 58 ms |
| **reference** | **6.7–6.8 µs** | **11 µs** |

In part one the start is small, and building the string is as cheap as tracing.

## Rejected attempts

None was written and measured. Two ideas from the other ports were left out on purpose:

- **A closed form for the step** (a square root) saves the 31 halvings, but it needs a floating-point
  correction or a hand-written integer square root, to save microseconds.
- **Tracing whole runs** of the password instead of single letters saves searches, for more code.

## Tests

`make test FILTER=Day08Tests` (under a second): the examples, with direct calls of the naive versions
because `expect` lets them abstain; passwords inside the seed; `letter(at:seed:)` against the built
string for the first 5000 letters of four seeds, and for the two of a one-letter seed; the ends of
three far blocks; one-letter seeds; empty passwords; the order of lines, blank lines and `\r\n`;
malformed inputs; the limits and overflow near `Int.max`; the refusals of the naive versions; 500
random inputs for part one and 30 for part two, all within the limits of the naive versions.

Checked by breaking the code: with the jump off by one, six tests fail; with the position limit off by
one, the limits test fails; with the binary search off by one, the test process traps.
