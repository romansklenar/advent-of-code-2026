# Day 8: Word Pass

Solution: [`src/bin/08.rs`](../src/bin/08.rs) · benchmark: [`benches/day08.rs`](../benches/day08.rs) ·
other languages: [Go](../../go/docs/day08.md), [Swift](../../swift/docs/day08.md),
[Kotlin](../../kotlin/docs/day08.md), [Python](../../python/docs/day08.md),
[Elixir](../../elixir/docs/day08.md), [Elm](../../elm/docs/day08.md),
[Ruby](../../ruby/docs/day08.md), [Rattle](../../rattle/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A short seed of letters grows in steps: step `n` (from 1) appends, reversed, the `n` letters that
start at letter `n`. The input gives the seed, a password start (1-based) and a length; part one
reads the password from the grown string, part two the same password 10^14 letters further. With
the example seed `abcde` the string has 71 letters after 11 steps, and the passwords are
`dceacbed` and `edebcaac`. Our answers are in `data/answers.txt`.

## Reference algorithm (`part_one`, `part_two`)

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), as in the Rattle
port. The string is never built: after `n` steps it has `seed + n(n + 1)/2` letters, and the `k`-th
letter of step `n`'s block is a copy of position `2n − k`, which is far smaller (about `2√(2p)`).
For each letter of the password (`letter_at`), find the block that holds position `p` by an
integer binary search for the smallest `n` with `length_after(n) >= p`, jump to `2n − k`, and
repeat until the position falls into the seed. No floating point, integer square root or `u128`;
the binary search adds a log factor to microseconds.

**Contract** (Rattle's): the three `key: value` lines in any order, blank lines and `\r\n` allowed.
An unknown line, a field given twice, a missing field, a seed that is not lower-case letters, an
unreadable number or start 0 are malformed. A password longer than 2^20 letters or reaching beyond
position 2^60 is unsupported, and a one-letter seed grows to two letters only, so a password beyond
them has no answer. All give `None`.

**Naive twins** (test oracles): part one builds the string letter by letter up to the password's
end. Part two cannot (10^14 letters would be 100 TB), so it jumps back once: it walks the steps one
by one to the block of each position and reads the targets (all below about 2.8 · 10^7) from a
string built naively that far.

## Best variant (`best::part_one_best`, `best::part_two_best`)

The earlier optimised version (`git show 90e72ff:rust/src/bin/08.rs`, notes in
`git show 90e72ff:rust/docs/day08.md`). It maps positions back the same way, but:

- **block lookup without a search** (`full_steps`): the largest `k` with `k(k + 1)/2 <= q` is
  `(⌊√(8q + 1)⌋ − 1) / 2`, an exact `u128` integer square root (outside the reference's rules);
- **part two maps whole runs** (`password_runs`): inside one block consecutive positions map to
  consecutive positions in reverse, so the part of the window in one block is a reversed copy of
  one shorter window, read recursively; part one maps letter by letter (`password`).

Where it differs from the reference: positions are 0-based internally, and the contract is looser
(no length or position limits, a repeated field overwrites the earlier one, the seed's letters are
not checked). An empty window on a one-letter seed is `""`, as in the reference.

## Measurements

Criterion `--quick`, real input. The best variant was first measured before the reference rewrite
(load average about 6.6), the naive and the reference one after it while other agents were busy
(load average 13–46), so compare the naive and reference rows with each other and the rest only
roughly. Measured again side by side (load average about 5.5) the best variant was still more than
10× faster than the reference in part one and more than 30× in part two.

| Version | `part_one` | `part_two` |
|---|---|---|
| naive | 0.85 µs | 15.0 ms |
| best: `u128` isqrt, runs in part two | 261 ns | 222 ns |
| **reference** (binary search per letter) | **4.2 µs** | **7.9 µs** |

Earlier steps: building the string by copying whole slices instead of single pushes was about 2×
faster, but mapping back made part one independent of the position (several hundred times faster
than building at position 10^6). In part two the runs were about 3.6× faster than mapping letter by
letter.

## Tests

`cargo test --bin 08`: the examples and the statement's 71-letter string, `letter_at` against
naively built strings, every short window and part two against the naive twins on random seeds,
one-letter seeds, the limits and the parser rules. `best::tests` add `full_steps` at block
boundaries up to `u64::MAX`, positions near `u64::MAX` against an independent binary search, and
agreement with the naive twins.
