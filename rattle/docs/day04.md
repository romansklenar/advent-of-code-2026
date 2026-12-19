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
empty document sums to 0 in part one (a sum over no barcodes). Part two is not a sum but the
shortest list for one barcode, and an empty document has no barcode to measure, so it has no
answer (`Error::NoAnswer`).

## The Rattle solution

For each period `p = 1, 2, …` (up to the barcode length, which always fits) the check walks one
residue class at a time (`offset`, `offset + p`, …), keeps the class's first legible colour in a
local variable and compares every later legible colour of the class with it, stopping at the first
conflict. A period that does not fit usually fails early in the first class. Comparing only
neighbours `s[i]` and `s[i + p]` would be wrong, since `?` matching is not transitive (`o??v???y`
with `p = 1`). Each period is at most its barcode's length, so the sums need no overflow check and
`Error::Unsupported` is never built. O(n · p) for a barcode of length n and answer p; the whole process (both parts) takes under
10 ms with `rustc -O`.

## Rattle notes

- Only `Vec<u8>`, `lines`, `trim`, `bytes`, `extend`, byte-literal `match` patterns, and
  `skip` with `step_by` to walk a residue class.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 3 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM;
  provisional, not a benchmark.
