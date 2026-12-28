# Day 1: Dusty Shed (Swift)

Solution: [`Day01.swift`](../Sources/AdventOfCode/Day01/Day01.swift) · tests:
[`Day01Tests.swift`](../Tests/AdventOfCodeTests/Day01Tests.swift) · other languages:
[Rust](../../rust/docs/day01.md), [Go](../../go/docs/day01.md),
[Kotlin](../../kotlin/docs/day01.md), [Python](../../python/docs/day01.md),
[Elixir](../../elixir/docs/day01.md), [Elm](../../elm/docs/day01.md),
[Ruby](../../ruby/docs/day01.md), [Rattle](../../rattle/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs, one per line. Part one: the product of the three most frequent
IDs. Part two: the product of the three least frequent ones, among those present.

The puzzle does not say what happens on equal counts; as in the other ports, the smaller ID ranks
first in both parts. Errors:

- fewer than three distinct IDs, also an empty input: `noAnswer`;
- a word that is not an integer that fits an `Int`: `malformed`;
- a product beyond `Int`: `unsupported`. The product is multiplied in rank order, so two
  huge IDs ranked before a 0 are refused, although the product is 0.

## Solution

The parts differ only in the ranking, a function passed in (`mostCommon`, `leastCommon`).

- **Naive:** for each distinct ID, count it by a scan of the whole list, sort all the counts, take
  three. O(n · k) for n IDs, k of them distinct. It uses no Dictionary; the parser and the ranking are
  shared with the reference, so the tests check those against fixed answers.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Count in a
  `Dictionary`, then insert each count into a sorted array of the best three and drop the fourth.
  O(n + k).
- **Best = reference:** a part takes well under a millisecond.

## What Swift brought

- **Tuples compare in order**, so a ranking with mixed directions is one line:
  `(b.count, a.id) < (a.count, b.id)` is "higher count first, then smaller ID".
- **A Dictionary iterates in a different order in every run.** The ranking must therefore be total;
  comparing the counts alone would give answers that change from run to run.
- **`split(whereSeparator: \.isWhitespace)` on a `String` is slow.** It finds the edges of every
  `Character` and looks up its Unicode properties. Splitting `input.utf8` made the reference about
  3.8× faster, so the shared `words` (`Support/Text.swift`) does that. It also handles `\r\n`, which is a
  single `Character` but two bytes. Every byte up to the space counts as a separator.
- **`Int(word)` returns nil both for a word and for a number that is too large.** Both are
  `malformed`, as in the Go port.

## Measurements

One call on the real input, parsing included, `bench 1`. Swift 6.4, Apple M4 Pro, load average about
6 (other work running), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive | 375 µs | 370 µs |
| **reference** | **90 µs** | **89 µs** |
| rejected: reference, sorting all the counts | 119 µs | 114 µs |
| rejected: reference, splitting on `Character` | 340 µs | 325 µs |
| rejected: naive, splitting on `Character` | 630 µs | 610 µs |

The sorting variant was run alternately with the reference, three times each. The `Character` rows
come from two earlier runs under a similar load. In a profile of that version most samples were in
`split` and `Character.isWhitespace`.

## Rejected attempts

- **Splitting on `Character`:** the obvious first version, see above.
- **Sorting all the counts** (`counts.map { … }.sorted(by:).prefix(3)`): shorter, but about 1.3×
  slower and not the shared algorithm.

Not tried: a dense count array and a hand-written number parser, as in Rust's best variant. At this
size they are not worth the code.

## Tests

`make test FILTER=Day01Tests`: the example; ties, also for the third place only; fewer than three
distinct IDs and empty input; blank lines, `\r\n`, spaces and tabs; signed IDs; malformed words and
an ID beyond `Int`; a product beyond `Int`; 500 seeded random lists on which both versions agree, with few
different IDs so that ties are common.

Checked by breaking the code: with ties going to the larger ID the tie test fails, and with a
reference that ignores the ranking the examples, ties and random lists fail.
