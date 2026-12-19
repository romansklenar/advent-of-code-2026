# Day 8: Word Pass

Solution: [`src/bin/08.rs`](../src/bin/08.rs) · benchmark: [`benches/day08.rs`](../benches/day08.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A short seed of letters grows in steps: step `n` (from 1) appends, reversed, the `n` letters that
start at letter `n`. The input gives the seed, a password start (1-based) and a length; part one
reads the password from the grown string, part two the same password 10^14 letters further. With
the example seed `abcde` the string has 71 letters after 11 steps, and the passwords are
`dceacbed` and `edebcaac`. Our answers are in `data/answers.txt`.

## Reference algorithm (since 2026-12-19)

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), as in the Rattle
port. The string is never built: after `n` steps it has `seed + n(n + 1)/2` letters, and the `k`-th
letter of step `n`'s block is a copy of position `2n − k`, which is far smaller (about `2√(2p)`).
For each letter of the password (`letter_at`):

1. find the block that holds position `p` by an **integer binary search** for the smallest `n`
   with `length_after(n) >= p` (`n` in `1 ..= 2^31`);
2. jump to `2n − k`; repeat until the position falls into the seed.

No floating point, integer square root or `u128` is needed; the binary search adds a log factor
to microseconds.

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

For the "best per language" benchmark the earlier optimised version lives on in `pub mod best`
below the reference code in `src/bin/08.rs`, restored from commit `90e72ff` (`git show
90e72ff:rust/src/bin/08.rs`, its notes in `git show 90e72ff:rust/docs/day08.md`). It maps
positions back the same way, but:

- **block lookup without a search** (`full_steps`): the largest `k` with `k(k + 1)/2 <= q` is
  `(⌊√(8q + 1)⌋ − 1) / 2`, an exact `u128` integer square root (`u128` is outside the
  reference's rules);
- **part two maps whole runs** (`password_runs`): inside one block consecutive positions map to
  consecutive positions in reverse, so the part of the window in one block is a reversed copy
  of one shorter window, read recursively; part one maps letter by letter (`password`).

Where it differs from the reference: positions are 0-based internally; the contract is the old
one (no length or position limits, a repeated field overwrites the earlier one, the seed's
letters are not checked), so it accepts more than the reference. One deliberate change against
the old code: an empty window on a one-letter seed is `""` instead of `None`, as in the
reference. The builders measured on the way (`extend_prealloc`, `extend_within`,
`part_one_with`) and the old naive twins were not restored.

Its tests (`best::tests`) cover the examples, the statement's 71-letter string, `full_steps` at
block boundaries up to `u64::MAX`, positions near `u64::MAX` against an independent binary
search, one-letter seeds and overflow, the parser, both readers against built strings, and
agreement with the naive twins on every window (start 1 … 90, length 0 … 12) over random seeds
and on part two for random seeds.

## Measurements

Criterion `--quick`, real input. The best variant was first measured before the reference rewrite
(load average about 6.6), the naive and the reference one after it while other agents were busy
(load average 13–46), so compare the naive and reference rows with each other and the rest only
roughly. Measured again side by side after restoring it (load average about 5.5) it was still
more than 10× faster than the reference in part one and more than 30× in part two.

| Version | `part_one` | `part_two` |
|---|---|---|
| naive | 0.85 µs | 15.0 ms |
| best: `u128` isqrt, runs in part two | 261 ns | 222 ns |
| **reference** (binary search per letter) | **4.2 µs** | **7.9 µs** |

History in short: building the string with `extend_from_within` instead of single pushes was
about 2× faster, but mapping back made part one independent of the position (several hundred times faster
than building at position 10^6). In part two the runs were about 3.6× faster than mapping letter
by letter.

## Tests

`cargo test --bin 08` (the best variant's tests are listed above): the examples, the
statement's 71-letter string, `letter_at` against built strings of 200 000 letters for random
seeds, every window (start 1 … 90, length 0 … 12) over
random seeds against the naive twin, part two against its naive twin on random seeds, one-letter
seeds, the limits (position 2^60, length 2^20, an overflowing start) and the parser rules.
