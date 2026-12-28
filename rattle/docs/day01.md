# Day 1: Dusty Shed (Rattle)

Solution: [`day01/src/main.rt`](../day01/src/main.rt) · other languages:
[Rust](../../rust/docs/day01.md), [Go](../../go/docs/day01.md), [Swift](../../swift/docs/day01.md),
[Kotlin](../../kotlin/docs/day01.md), [Python](../../python/docs/day01.md),
[Elixir](../../elixir/docs/day01.md), [Elm](../../elm/docs/day01.md),
[Ruby](../../ruby/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs, one per line. Part one: the product of the three most frequent
IDs. Part two: the product of the three least frequent IDs (of those present). On equal counts the
smaller ID ranks first. Fewer than three distinct IDs: no answer (`Error::NoAnswer`); a word that is
not an integer: malformed input (`Error::Input`); a product beyond `i64`: `Error::Unsupported`.

## The Rattle solution

Both parts tally the IDs into a `HashMap<i64, usize>`, then one pass over the map keeps the three
first-ranked `(count, id)` pairs in order (the reference algorithm of
[`docs/algorithms.md`](../../docs/algorithms.md)). The ranking is a function passed in: part one by
count descending, then ID ascending; part two by the pair's natural order. IDs are distinct, so the
ranking is a total order and the result does not depend on the map's iteration order (a test checks
it). O(n + k) for n lines and k distinct IDs.

**Best variant:** best = reference, no `best.rt`. Rejected: sorting all k pairs (O(k log k)),
about 10 % slower per part. Times: [`docs/benchmarks.md`](../../docs/benchmarks.md).

## Rattle notes

- `HashMap` is the dialect's "loose" version (`std::lang::rust`), which has no laws, so Rattle
  proves the program safe but nothing about the ranking. The ranking is a function pointer
  (`fn((usize, i64), (usize, i64)) -> bool`), which the dialect accepts.
- The tests embed the example as a `#[cfg(test)] const`, since Rattle has no `include_str!`.
- The proved build (`scripts/check.sh`, compiler `3237c14`, `o3 = True`) gives a verdict, its tests
  pass under `rattle_test`, and both answers match `data/answers.txt`.
