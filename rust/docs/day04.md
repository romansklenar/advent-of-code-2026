# Day 4: Perilous Pier

Solution: [`src/bin/04.rs`](../src/bin/04.rs) · benchmark: [`benches/day04.rs`](../benches/day04.rs)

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
try `p = 1, 2, …` and check each period **class by class** (`fits_by_class`): walk `offset`,
`offset + p`, … for one class at a time, remembering its first known colour, and stop at the first
conflict, which a wrong `p` usually hits within the first classes. The barcode's own length always
fits. O(n · answer) in the worst case, no scratch memory.

**Contract:** barcodes are words separated by any whitespace (a space now separates barcodes, as in
Go; it was malformed before). Any character other than the six colours and `?` is malformed
(`None`). An empty input sums to 0 in part one (the shared "empty sum is 0" rule; Go reports no
answer there) and has no barcode in part two (`None`; it was `Some(0)` before).

**Naive twins** (test oracles): for each `p`, one pass over the barcode with a scratch array of the
first known colour per class `i % p`.

## What was removed and why

Part one used bit planes (one `u64` per colour), a table of the multiples of each shift and a
minimal-period table, with the naive code as a fallback above 64 positions; part two a strided
prefix filter plus a chunked full check. Both were Rust-specific and gained little where parsing
dominates, so the decision was the class-by-class check everywhere. Removed with them: `Planes`,
`flatten`, `classes_fit`, `period_fits` and the lookup tables.

## Measurements

Criterion `--quick`, real input. The removed version was measured before the change (load
average about 6.6), the naive and the reference one after it while other agents were busy (load
average 13–46), so compare the naive and reference rows with each other and the rest only roughly:

| Version | `part_one` | `part_two` |
|---|---|---|
| naive (scratch array) | 160 µs | 1.54 ms |
| removed: bit planes / filtered chunks | 29.4 µs | 16.4 µs |
| **reference** (class by class) | **65 µs** | **74 µs** |

History in short: the bit planes halved part one against the first naive version (63 µs); for
part two the prefix filter and chunked check were about 3.4× faster than the naive search (56 µs).

## Tests

`cargo test --bin 04`: the examples, the statement's single barcodes (including `r?g`, where only
the distance-2 pair conflicts), input shape (empty, whitespace, unknown colours), part-two edge
cases across line breaks, and generated random and periodic documents on which the reference must
match the naive twin.
