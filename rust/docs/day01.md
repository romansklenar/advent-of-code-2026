# Day 1: Dusty Shed

Solution: [`src/bin/01.rs`](../src/bin/01.rs) · benchmark: [`benches/day01.rs`](../benches/day01.rs) ·
other languages: [Go](../../go/docs/day01.md), [Swift](../../swift/docs/day01.md),
[Kotlin](../../kotlin/docs/day01.md), [Python](../../python/docs/day01.md),
[Elixir](../../elixir/docs/day01.md), [Elm](../../elm/docs/day01.md),
[Ruby](../../ruby/docs/day01.md), [Rattle](../../rattle/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs. Part one multiplies the three most frequent IDs, part two the
three least frequent ones (among the IDs that occur at all). On equal counts the smaller ID ranks
first. The example gives `186276` and `193050` (`data/examples/01.txt`). Our answers are in the
gitignored `data/answers.txt`.

## Reference algorithm (since 2026-12-19)

Both parts use the shared reference from [`../../docs/algorithms.md`](../../docs/algorithms.md):
count the IDs in the default `HashMap` (`tally`), then one pass over the counts keeps the best
three by the ranking order (`product_of_best`) and multiplies them with `checked_mul`. The ranking
compares `(count, id)` explicitly, so the result does not depend on the map's iteration order.
O(n + k) for n IDs and k distinct IDs; no assumption about the ID range.

**Contract** (as in the Go and Rattle ports): any whitespace separates IDs (several on a line,
blank lines and `\r\n` are fine); IDs are `i64` (negative ones too; `str::parse` also accepts a
leading `+`, like Go's `Atoi`). A word that is not an integer, fewer than three distinct IDs, or a
product beyond `i64` give `None`. The answer type is `i64`.

**Naive twins** (`part_one_naive`, `part_two_naive`, test oracles): the same counting, then sort
every pair and take the first three.

## Best variant (`best::part_one_best`, `best::part_two_best`)

The earlier optimised version (`git show 90e72ff:rust/docs/day01.md` for its notes): a hand-written
byte parser, a dense count array for IDs below 2^16 (`FxHashMap` above), and a fixed three-slot
selection over pairs in ascending ID order. Where it differs from the reference:

- input contract: one unsigned ID per line (spaces and tabs around it allowed); several IDs on a
  line, negative IDs or a leading `+` are malformed (`None`);
- returns `u64`, the reference `i64`; the benchmark and tests compare after conversion;
- the dense array relies on small IDs and FxHash is Rust-specific, which is why neither is in the
  reference.

## Measurements

Criterion `--quick`, real input. The best variant was measured before the reference rewrite (load
average about 6.6), the naive and the reference one after it while other agents were busy (load
average 13–46), so compare the naive and reference rows with each other and the rest only roughly:

| Version | `part_one` | `part_two` |
|---|---|---|
| naive (sort all pairs) | 47.6 µs | 48.0 µs |
| best: byte parser + dense array (`best::`) | 9.5 µs | 9.5 µs |
| **reference** | **38.2 µs** | **38.2 µs** |

History in short: the first version (`lines()` + `HashMap` + full sort) took about 60 µs; the
dense array and the hand-written parser brought it to about 15 µs, most of it parsing. Rejected: a
sort-based part two (about 2× slower than the array).

## Tests

`cargo test --bin 01`: the examples, ties, no answer, malformed and overflowing input for every
version, and generated inputs on which the reference and the best variant must agree with the
naive twin.
