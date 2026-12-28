# Day 1: Dusty Shed (Elm)

Solution: [`Day01.elm`](../src/Day01.elm) · tests: [`Day01Test.elm`](../tests/Day01Test.elm) · other languages:
[Rust](../../rust/docs/day01.md), [Go](../../go/docs/day01.md), [Swift](../../swift/docs/day01.md),
[Kotlin](../../kotlin/docs/day01.md), [Python](../../python/docs/day01.md), [Elixir](../../elixir/docs/day01.md),
[Ruby](../../ruby/docs/day01.md), [Rattle](../../rattle/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs. Part one: the product of the three most common IDs. Part two: the product of the
three least common ones, among those present.

The puzzle does not say what happens when IDs are equally common; as in the other ports, the smaller ID ranks first in
both parts. Every character up to the space separates IDs, no other blank does. Errors:

- fewer than three distinct IDs, also an empty input: `NoAnswer`. `7`, `+7` and `07` are the same ID;
- a word that is not an integer, or an ID beyond 2⁵³ − 1: `Malformed`, whatever else is wrong with the input;
- a product beyond 2⁵³ − 1: `Unsupported`. The IDs are multiplied in rank order, so two huge IDs ranked before a 0 are
  refused, although the product is 0.

This is the contract of Swift and Kotlin with a smaller range of numbers: they have 64 bits.

## Solution

The parts differ only in the ranking, a function passed in. It turns an ID and its count into a pair to sort by:
`( -count, id )` for the most common first, `( count, id )` for the least common first.

- **Naive:** counts each distinct ID by going through the whole list again, sorts all the ranks and takes three.
  O(n · k + k log k) for n IDs, k of them distinct. It shares the parser, the rankings and the product with the
  reference, so tests with fixed answers check those.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Counts in a `Dict`, then goes
  through the counts once and keeps the best three in a sorted list. O(n log k), as a `Dict` is a balanced tree and not
  a hash map.
- **Best = reference:** a part takes well under 10 ms.

## What Elm brought

- **Tuples compare in order**, so a ranking is a pair and needs no comparison function. Negating the count turns its
  order around; that is safe here, as a count is never near the limit.
- **A `Dict` always iterates by ascending key**, so the result could not change from run to run. The ID is part of the
  rank all the same: the rule is then written down and does not depend on the order of the pass.
- **`List.sortBy` computes its key again for every comparison** (`_List_sortBy` in the compiled program). The very first
  naive version counted inside that key, and its first call took about 140 ms; computing all the ranks before
  `List.sort` brought it to 17–18 ms.
- **`*` rounds silently beyond 2⁵³**, so the product uses `Checked.mul`. With a plain `*` only the two tests with a
  product out of range fail; the example and the real input do not notice.

## Measurements

One warm call on the real input, parsing included, `scripts/aoc.js bench --one`, two or three runs each. Node 26.15.1,
Elm 0.19.3, Apple M4 Pro, load average 6.3 to 9.2 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 11.9–12.2 ms | 12.0 ms | 17–18 ms |
| **reference** | **549–569 µs** | **528–534 µs** | 3.5–4.0 ms |

The same sources through elm-optimize-level-2 0.4.0, in turns with the plain program at load 5.9: part one
396–416 µs against 544–567 µs, part two 417 µs against 545 µs, so about 1.3× faster.

Variants of part one, run in turns with the reference in the same session:

| Variant | Time | Against the reference |
|---|---|---|
| parsing alone (`Text.words` and `Text.toNumber`) | 206–223 µs | about 40 % of it |
| sorting the IDs and counting runs, no `Dict` | 506–548 µs | 4 to 8 % faster |
| **the reference itself** | **549–569 µs** | |
| sorting all the counts | 604–638 µs | 1.1× slower |
| keeping three with `List.sort` on four | 628–782 µs | 1.1 to 1.4× slower |

A profile of the reference, warm-up included, has 21 % of the samples in `_Utils_cmp`, the generic comparison that both
`Dict` and `<` on tuples call, and 13 % in `String.split`; `Dict.balance` and `Dict.insertHelp` follow with 10 % and
7 %. With parsing at about 40 % of the time, counting and ranking are the larger share.

## Rejected attempts

- **Sorting the IDs and counting runs of equal ones** needs no `Dict` and is slightly faster, but it is not the shared
  algorithm, and the gain is far from the factor of two that a best version needs.
- **Sorting all the counts** saves the function `insert`, but is slower and not the shared algorithm.
- **`List.take 3 (List.sort (new :: best))`** in place of `insert` is the shortest way to keep three, and the slowest.
  The likely reason is that each sort copies the list into a JavaScript array and back; this was not measured by itself.

Not tried: an `Array` of counts in place of the `Dict`. It assumes small IDs, and `Array` is a tree in Elm too.

## Tests

`make test FILTER=day01`: the example; equally common IDs, also for the third place only; fewer than three distinct
IDs, one ID in several spellings, empty input; blank lines, tabs and `\r\n`; malformed words, also together with the
other two errors; products and IDs at and beyond the edge of the range, and a zero before and after the overflow; 1 000
seeded random lists per part, with few different IDs so that ties are common; the accepted answers.

Checked by breaking the code:

- the reference gives equal counts to the later ID: the tests of ties, those of a zero beside huge IDs
  and the random lists fail;
- the reference never replaces its third ID: the example, the random lists and the accepted answers fail;
- the larger ID ranks first in part one, in both versions: fixed answers fail, among them those for ties, but the random
  lists do not, as the versions still agree;
- a plain `*` in both versions: only the two tests with a product out of range fail.
