# Day 4: Perilous Pier (Rattle)

Solution: [`day04/src/main.rt`](../day04/src/main.rt) · other languages:
[Rust](../../rust/docs/day04.md), [Ruby](../../ruby/docs/day04.md), [Go](../../go/docs/day04.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line is a barcode of six colours (`r o y g b v`) where `?` marks an illegible position. A
printer repeats a list of instructions (colours) until the barcode's length is reached; find the
shortest list whose output matches every legible colour (a `?` accepts anything). That is the
smallest period `p >= 1` such that each residue class mod `p` holds at most one distinct legible
colour; a barcode of only `?` needs one instruction. Part one: the sum over all lines. Part two: the
lines joined into one long barcode (all line breaks and surrounding whitespace removed); its
shortest list. Blank lines are skipped; any other character is malformed input (`Error::Input`). An
empty document sums to 0 in part one and is an empty barcode without an answer in part two
(`Error::NoAnswer`).

## The Rattle solution

For each period `p = 1, 2, …` (up to the barcode length, which always fits) the check keeps the
first legible colour seen in each residue class and compares every later legible colour of the class
with it, stopping at the first conflict. Comparing only neighbours `s[i]` and `s[i + p]` would be
wrong, since `?` matching is not transitive (`o??v???y` with `p = 1`). The scratch `Vec` is reused
across periods. O(n · p) for a barcode of length n and answer p; the whole process (both parts) takes under
10 ms with `rustc -O`.

## Rattle notes

- Only `Vec<u8>`, `lines`, `trim`, `bytes`, byte-literal `match` patterns and `checked_add`.
- `fits` takes the scratch buffer as `&mut Vec<u8>` and calls `clear`/`push` on it.
- TODO after the Rattle build: the verdict, build and run times.
