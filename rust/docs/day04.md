# Day 4: Perilous Pier

Solution: [`src/bin/04.rs`](../src/bin/04.rs) · benchmark: [`benches/day04.rs`](../benches/day04.rs) ·
other languages: [Go](../../go/docs/day04.md), [Swift](../../swift/docs/day04.md),
[Kotlin](../../kotlin/docs/day04.md), [Python](../../python/docs/day04.md),
[Elixir](../../elixir/docs/day04.md), [Elm](../../elm/docs/day04.md),
[Ruby](../../ruby/docs/day04.md), [Rattle](../../rattle/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Barcodes are strings of the colours `r o y g b v` with `?` for an unreadable spot. A printer
repeats a list of colours cyclically; the shortest list that reproduces every known colour is the
smallest **period** `p` such that every residue class `i mod p` holds at most one known colour.
Part one sums the periods of the barcodes (one per line); part two is the period of all lines
joined into one barcode. Both examples give `16` (`data/examples/04.txt`, `04-2.txt`); our answers
are in `data/answers.txt`.

## Reference algorithm (since 2026-12-19)

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), as in Go and Rattle:
try `p = 1, 2, …` and check each period **class by class** (`fits_by_class`), stopping at the first
conflict, which a wrong `p` usually hits within the first classes. The barcode's own length always
fits. O(n · answer) in the worst case, no scratch memory.

**Contract:** barcodes are words separated by any whitespace (in Ruby too; the other
ports read one per line). Any character other than
the six colours and `?` is malformed (`None`). An empty input sums to 0 in part one (the shared
"empty sum is 0" rule) and has no barcode in part two (`None`).

**Naive twins** (test oracles): for each `p`, one pass over the barcode with a scratch array of the
first known colour per class `i % p`.

## Best variant (`best::part_one_best`, `best::part_two_best`)

The earlier optimised version (`git show 90e72ff:rust/docs/day04.md` for its notes and rejected
attempts). Where it differs from the reference:

- part one: each barcode becomes bit planes (three `u64` for the colour code, one for "known"),
  all shifts are compared at once by XOR, and a period fits when none of its multiples is a bad
  shift (`MULTIPLES`, plus `MIN_PERIOD` for barcodes of up to 8 positions). Barcodes over 64
  positions fall back to the reference's `period`;
- part two: the same search over `p` on flattened colour codes, with a cheap filter on the first
  `PREFIX_CLASSES` residue classes before a chunked, branch-free full check;
- the tables and bit planes are Rust-specific and gain most where parsing does not dominate,
  which is why the reference checks class by class;
- input contract: barcodes end at `\n` and `\r` is ignored anywhere, so spaces and tabs are
  malformed; an empty document gives `Some(0)` in part two (the reference: `None`).

`best::tests` check the examples, the lookup tables, the long-barcode fallback, `period_fits` /
`classes_fit` against a plain check for every `p`, and agreement with the naive twins on generated
documents.

## Measurements

Criterion `--quick`, real input. The best version was measured before the change (load
average about 6.6), the naive and the reference one after it while other agents were busy (load
average 13–46), so compare the naive and reference rows with each other and the rest only roughly:

| Version | `part_one` | `part_two` |
|---|---|---|
| naive (scratch array) | 160 µs | 1.54 ms |
| best: bit planes / filtered chunks | 29.4 µs | 16.4 µs |
| **reference** (class by class) | **65 µs** | **74 µs** |

Earlier steps: the bit planes halved part one against the first naive version (63 µs); for part
two the prefix filter and chunked check were about 3.4× faster than the naive search (56 µs).

## Tests

`cargo test --bin 04`: the examples, the statement's single barcodes, input shape, part-two edge
cases across line breaks, and generated documents on which the reference must match the naive twin.
