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

## Proved correct (both parts' core)

The shortest list for one barcode is plain Rattle with contracts, in
[`day04/src/period.rt`](../day04/src/period.rt) (`fits` and `shortest`); parsing and the sums stay in
the Rust dialect, which calls `shortest` for each barcode (part one) and for the joined one (part two).

- **The spec is the puzzle's meaning** ([`specs/Lib.antt`](../day04/specs/Lib.antt)): a list of
  `p` instructions printed again and again puts instruction `i % p` at position `i`, so it can
  print the barcode iff any two legible positions with the same `i % p` show the same colour
  (`Prints code p`). It says nothing about how to check that.
- **The code checks it differently**: one class at a time, each legible colour against the
  *first* legible colour of its class, never against its neighbour (a `?` matches anything, so
  matching does not chain). `fits` returns `true` exactly when `Prints` holds (both directions are
  contracts), and `shortest` returns `p ≥ 1` with `Prints code p` and no shorter `q` that prints.
  Both are `#[total]`.
- **The proof**: loop invariants in [`proofs/Invariants.antt`](../day04/proofs/Invariants.antt),
  with their two predicates in [`specs/Classes.antt`](../day04/specs/Classes.antt) (classes done;
  what the scan of the current class has seen), and three lemmas in
  [`proofs/Lib.antt`](../day04/proofs/Lib.antt): a position that holds a value is inside the list,
  a list as long as the barcode always prints it, and a finished class extends the consistent
  ones. One step (moving to the next class) is answered by hand; the default tactic does the rest,
  including the `false` branch, whose two positions witness that no list prints the barcode.
- **Checked against itself**: comparing with the previous position of the class (even a `?`)
  instead of the first legible colour, or starting the search at 2, makes the build fail.

Not covered: parsing (the dialect's `lines` and `bytes` have no contracts), and the spec is a
proposition with quantifiers, so unlike day 2's it is not evaluated on the puzzle's examples (the
tests still check those).

## Rattle notes

- Only `Vec<u8>`, `lines`, `trim`, `bytes`, `extend`, byte-literal `match` patterns, and
  `skip` with `step_by` to walk a residue class.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 3 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM;
  provisional, not a benchmark.
