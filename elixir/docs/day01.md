# Day 1: Dusty Shed (Elixir)

Solution: [`day01.ex`](../lib/aoc/day01.ex) · tests: [`day01_test.exs`](../test/aoc/day01_test.exs) · other languages:
[Rust](../../rust/docs/day01.md), [Go](../../go/docs/day01.md), [Swift](../../swift/docs/day01.md),
[Kotlin](../../kotlin/docs/day01.md), [Python](../../python/docs/day01.md), [Elm](../../elm/docs/day01.md),
[Ruby](../../ruby/docs/day01.md), [Rattle](../../rattle/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs. Part one: the product of the three most frequent IDs. Part two: the product of the
three least frequent ones, among those present.

The puzzle does not say what happens on equal counts; as in the other ports, the smaller ID ranks first in both parts.
Every byte up to the space separates IDs. `7`, `+7` and `07` are the same ID. Errors:

- fewer than three distinct IDs, also an empty input: `:no_answer`;
- a word that is not an integer: `:malformed`, also where there would be no answer.

**Difference from the other ports:** integers are exact, so neither a large ID nor a large product is an error. Rust,
Go, Swift, Kotlin and Rattle refuse a product beyond 64 bits; Ruby is exact too. Only a number beyond the virtual
machine's own limit, over a million digits, is `:unsupported`.

## Solution

The parts differ only in the rank of an ID, a tuple that sorts ascending: `{-count, id}` or `{count, id}`.

- **Naive:** counts each distinct ID by going through the whole list again, sorts all the ranks and takes three.
  O(n · k + k log k) for n IDs, k of them distinct. It uses no map of counts. It shares the parser, the ranks and the
  product with the reference, so tests with fixed answers check those.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). `Enum.frequencies/1` counts, then
  one pass over the map keeps the best three ranks in a sorted list. O(n + k).
- **Best = reference:** a part takes well under a millisecond.

## What Elixir and the BEAM brought

- **Tuples compare element by element**, so a rank needs no comparison function. Negating the count is safe, as integers
  have no smallest value.
- **`Enum.frequencies/1` counts in one call.** The standard library has no "smallest three", hence `keep_three/2`; its
  guard rejects a rank that is not among the best three with a single comparison.
- **The shape of the list is the check:** `product/1` matches exactly three ranks, everything shorter is `:no_answer`.
- **A small map hides a missing tie-break.** Up to 32 keys a map happens to iterate in ascending order, so a pass that
  keeps the first of two equal counts looks correct. Only a test with more distinct IDs catches it.

## Measurements

One warm call on the real input, parsing included. Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average about 6 (other
work running), so **provisional**. Two rounds in turns with the variants below; the naive version and part two ran once:

| Version | Part one | Part two |
|---|---|---|
| naive | 5.6 ms | 5.7 ms |
| **reference** | **313–341 µs** | **331 µs** |

The first call of the reference took 2.4 ms, which includes loading the code.

Where the time of part one goes, measured by stopping after each step:

| Up to and including | Time | The step alone (difference) |
|---|---|---|
| splitting into words | 28–30 µs | 28–30 µs |
| reading the numbers | 90–92 µs | about 60 µs |
| counting | 289–319 µs | about 200 µs |
| choosing three and multiplying | 313–341 µs | about 25 µs |

Counting in the map is about two thirds of the whole.

## Rejected attempts

Part one, in the same runs as the reference (313–341 µs):

| Variant | Time |
|---|---|
| sorting the IDs, then `Enum.chunk_by/2` instead of a map | 212–226 µs |
| inserting into the best three by hand, without `Enum.sort/1` | 315–329 µs |
| sorting all the ranks | 347–396 µs |
| counting the words as text, then reading each distinct one | 371–375 µs |

- **Sorting the IDs** puts equal ones side by side, and the length of each run is the count. It is about 1.5× faster
  than the map, but not the shared algorithm, and far below the millisecond from which a best variant is worth its code.
- **Inserting by hand** needs four more clauses and saves nothing measurable.
- **Sorting all the ranks** is one function shorter, but slower and not the shared algorithm.
- **Counting the text first** reads fewer numbers, but it is slower, and it needs a second map, as `7`, `+7` and `07`
  must be added up. The likely reason is that a binary costs more to hash than a small integer; this was not profiled.

Not tried: `:counters` or a tuple indexed by ID, as in Rust's best variant. They assume small IDs.

## Tests

`make test FILTER=day01`: the example; ties, also for the third place only; fewer than three distinct IDs and empty
input; several spellings of one ID; spaces, tabs, blank lines and `\r\n`; zero, negative and very large IDs with their
exact product; malformed words and invalid UTF-8; 1 000 seeded random lists of few different IDs, so with many ties,
and 50 of more than 32 distinct IDs, on which both versions agree; the accepted answers.

Checked by breaking the code:

- the one pass never replaces the third: the example, the ties, all random lists and the accepted answers fail;
- it keeps the first of two equal counts: only the lists of more than 32 distinct IDs fail;
- the larger ID ranks first in both versions: only the tie test fails, as the versions still agree.
