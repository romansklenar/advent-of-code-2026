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
  naive version counted inside that key, and its first call took about eight times as long as now, when all the ranks are
  computed before `List.sort`.
- **`*` rounds silently beyond 2⁵³**, so the product uses `Checked.mul`. With a plain `*` only the two tests with a
  product out of range fail; the example and the real input do not notice.

## Measurements

One warm call on the real input, parsing included, on the quiet VM of [`docs/benchmarks.md`](../../docs/benchmarks.md)
(Node 26.15.1, one version after another):

| Version | Part one | Part two | First call | After elm-optimize-level-2 |
|---|---|---|---|---|
| naive | 21.4 ms | 22.1 ms | 32.6 ms / 32.8 ms | 20.8 ms / 20.8 ms |
| **reference** | **1.32 ms** | **1.35 ms** | 10.6 ms / 10.8 ms | 1.27 ms / 1.23 ms |

Variants compared with the reference during development, so given only as ratios:

| Variant of part one | Against the reference |
|---|---|
| parsing alone (`Text.words` and `Text.toNumber`) | about 40 % of it |
| sorting the IDs and counting runs, no `Dict` | 4 to 8 % faster |
| sorting all the counts | 1.1× slower |

A profile of the reference, warm-up included, has 21 % of the samples in `_Utils_cmp`, the generic comparison that both
`Dict` and `<` on tuples call, and 13 % in `String.split`; `Dict.balance` and `Dict.insertHelp` follow with 10 % and
7 %. With parsing at about 40 % of the time, counting and ranking are the larger share.

## Rejected attempts

- **Sorting the IDs and counting runs of equal ones** needs no `Dict` and is slightly faster, but it is not the shared
  algorithm, and the gain is far from the factor of two that a best version needs.
- **Sorting all the counts** is slower and not the shared algorithm.
- **An `insert` of our own** for the best three, in place of `List.take 3 (List.sort (new :: best))`: longer and not
  faster.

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
