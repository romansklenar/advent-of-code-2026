# Day 1: Dusty Shed (Python)

Solution: [`aoc/day01.py`](../aoc/day01.py) · tests: [`tests/test_day01.py`](../tests/test_day01.py) · other
languages: [Rust](../../rust/docs/day01.md), [Go](../../go/docs/day01.md), [Swift](../../swift/docs/day01.md),
[Kotlin](../../kotlin/docs/day01.md), [Elixir](../../elixir/docs/day01.md), [Elm](../../elm/docs/day01.md),
[Ruby](../../ruby/docs/day01.md), [Rattle](../../rattle/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs. Part one: the product of the three most frequent IDs. Part two: the product of the
three least frequent ones, among those present.

The puzzle does not say what happens on equal counts; as in the other ports, the smaller ID ranks first in both parts.
Every character up to the space separates IDs, no other blank does. Errors:

- fewer than three distinct IDs, also an empty input: `NoAnswer`;
- a word that is not an integer: `Malformed`, also when there are too few IDs.

## Solution

The parts differ only in the key that ranks an ID: `(-count, id)` or `(count, id)`.

- **Naive:** counts each distinct ID with `list.count`, which goes through the whole list again, sorts all of them and
  takes three. O(n · k + k log k) for n IDs, k of them distinct. It uses no dictionary; the parser and the product are
  shared with the reference, so tests with fixed answers check those.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Counts in a `Counter`, then
  `heapq.nsmallest(3, …)` goes through the distinct IDs once and keeps the best three. O(n + k).
- **Best = reference:** a part takes far less than 10 ms.

## What Python brought

- **The whole algorithm is in the standard library:** `Counter`, `nsmallest` with a key, and `math.prod`.
- **`Counter.most_common(3)` is a trap.** It ranks equal counts by their first appearance in the list, not by the ID.
  The example and the real input do not notice; the tests of ties do.
- **Negating the count turns the order around safely,** as integers have no smallest value.
- **Integers are exact.** IDs and products beyond 64 bits just work, where Go, Swift, Kotlin, Rust and Rattle refuse
  them. Two huge IDs ranked before a 0 give 0, which Swift and Kotlin refuse.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 410.74 µs | 345.03 µs |
| two | **reference** | 407.72 µs | 341.59 µs |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `make bench DAYS=1`, one run. Python 3.15, JIT off, Apple M4 Pro,
load average 5.9 to 6.1 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 3.99 ms | 4.08 ms | 3.9 ms |
| **reference** | **203 µs** | **210 µs** | 0.3 ms |

Variants of part one, run in turns with the reference, two rounds, load average 5.8:

| Variant of the reference | Time | Against the reference |
|---|---|---|
| **the reference itself** | **201–203 µs** | |
| `split()` and `int()` instead of `words` and `to_number` | 113–117 µs | 1.8× faster |
| counting in a loop written out | 220–233 µs | 1.1× slower |
| sorting all the IDs, then `[:3]` | 232–235 µs | 1.2× slower |
| parsing alone, no counting or ranking | 140 µs | |

So parsing is about 70 % of the reference.

## Rejected attempts

- **`split()` and `int()`** save more than 40 % of the time, but accept `1_000`, digits of other scripts and more blanks than the
  other ports do. The strict parser costs about 0.1 ms, too little to give up the shared contract.
- **Counting in a loop** is slower than `Counter`, and longer.
- **Sorting all the IDs** is as short, but slower and not the shared algorithm.

Not tried: a list of counts in place of the dictionary, as in Rust's best variant. It assumes small IDs, and at this
size it is not worth the code.

## Tests

`make test FILTER=day01`: the example; ties, also for the third place only, with IDs whose order as text or in the list
differs from their order as numbers; fewer than three distinct IDs and empty input; blanks, `\r\n` and signs; malformed
words; IDs and products beyond 64 bits; 500 seeded random lists of few different IDs, on which both versions agree and
which reach both answers and `NoAnswer`; the accepted answers.

Checked by breaking the code:

- `most_common(3)` in the reference: both tests of ties and the random lists fail;
- the larger ID ranks first in the reference: the same three fail;
- the larger ID ranks first in both versions: only the tests of ties fail, as the versions still agree;
- the product cut to 64 bits: the tests with big or negative numbers fail.
