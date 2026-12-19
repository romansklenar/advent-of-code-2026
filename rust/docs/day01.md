# Day 1: Dusty Shed

Solution: [`src/bin/01.rs`](../src/bin/01.rs) · benchmark: [`benches/day01.rs`](../benches/day01.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs. Part one multiplies the three most frequent IDs, part two the
three least frequent ones (among the IDs that occur at all). On equal counts the smaller ID ranks
first. The example gives `186276` and `193050` (`data/examples/01.txt`). Our answers are in the
gitignored `data/answers.txt`.

## Reference algorithm (since 2026-12-19)

Both parts use the shared reference from [`../../docs/algorithms.md`](../../docs/algorithms.md), so
the cross-language benchmark compares the languages on the same algorithm:

1. **Count** (`tally`): split the input on any whitespace, parse each word as an `i64`, count in
   the default `HashMap<i64, u64>`.
2. **Keep the best three** (`product_of_best`): one pass over the counts. A pair that does not
   rank before the third best is rejected with one comparison; a better one is added, the (at most
   four) pairs are sorted by the ranking order and cut back to three. The ranking compares
   `(count, id)` explicitly, so the result does not depend on the map's iteration order.
3. **Product** with `checked_mul`.

O(n + k) for n IDs and k distinct IDs; no assumption about the ID range.

**Contract** (as in the Go and Rattle ports): any whitespace separates IDs (several on a line,
blank lines and `\r\n` are fine); IDs are `i64` (negative ones too; `str::parse` also accepts a
leading `+`, like Go's `Atoi`). A word that is not an integer, fewer than three distinct IDs, or a
product beyond `i64` give `None`. The answer type is now `i64`.

**Naive twins** (`part_one_naive`, `part_two_naive`, test oracles): the same counting, then sort
every pair by the ranking order and take the first three.

## What was removed and why

The earlier optimised version parsed bytes by hand (one ID per line, `u64`), counted IDs below
2^16 in a dense array and larger ones in an `FxHashMap`, and picked the top three from pairs in
ascending ID order. The dense array relied on our input's small IDs and FxHash is a Rust-specific
choice, so both left with the switch to one algorithm per language. Its `product` also panicked
on overflow; overflow is now `None`.

## Measurements

Criterion `--quick`, real input. The removed version was measured before the change (load
average about 6.6), the naive and the reference one after it while other agents were busy (load
average 13–46), so compare the naive and reference rows with each other and the rest only roughly:

| Version | `part_one` | `part_two` |
|---|---|---|
| naive (sort all pairs) | 47.6 µs | 48.0 µs |
| removed: byte parser + dense array (2026-12-08 … 12-19) | 9.5 µs | 9.5 µs |
| **reference** | **38.2 µs** | **38.2 µs** |

History in short: the first version (`lines()` + `HashMap` + full sort) took about 60 µs; the
dense array and the hand-written parser brought it to about 15 µs, most of it parsing. A sort-based
part two (`part_two_sorted`, about 2× slower than the array) was rejected on 2026-12-08 and removed
on 2026-12-13.

## Tests

`cargo test --bin 01`: the examples, ties for third place (the smaller ID wins), fewer than three
distinct IDs, malformed words, an overflowing product, whitespace and negative IDs (each for both
versions), and 300 generated inputs on which the reference and the naive twin must agree.
