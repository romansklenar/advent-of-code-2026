# Day 1: Dusty Shed (Rattle)

Solution: [`day01/src/main.rt`](../day01/src/main.rt) · other languages:
[Rust](../../rust/docs/day01.md), [Ruby](../../ruby/docs/day01.md), [Go](../../go/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs, one per line. Part one: the product of the three most frequent
IDs. Part two: the product of the three least frequent IDs (of those present). On equal counts the
smaller ID ranks first. Fewer than three distinct IDs: no answer (`Error::NoAnswer`); a word that is
not an integer: malformed input (`Error::Input`); a product beyond `i64`: `Error::Unsupported`.

## The Rattle solution

Both parts parse each word and tally it straight into a `HashMap<i64, usize>` (a word that is not
an integer stops with `Error::Input` through `map_err` and `?`). One pass over the map then keeps
the three best `(count, id)` pairs in order, inserting each pair into a list of at most three; the
ranking is a plain function passed in: part one ranks by count descending and then ID ascending,
part two by the tuple's natural order. IDs are distinct, so the ranking is a total order and the
result does not depend on the map's iteration order. The product of the three uses `checked_mul`
with `ok_or_else`. O(n + k) for n lines and k distinct IDs.

**Changed for the same-algorithm benchmark** ([`docs/algorithms.md`](../../docs/algorithms.md)):
the parts used to turn the map into a vector of pairs and sort all of it (O(k log k)); the
reference algorithm shared by every port keeps the top three in one pass, as the Go port did. A test checks that the order of the
input does not change the result.

The file is in the Rust dialect, so it is plain Rust apart from the first line: the same code
compiles with `rustc` (`scripts/rustc-check.sh 01`), which checks the logic against the examples and
the accepted answer before the Rattle compiler sees it.

**Best variant:** best = reference, no `best.rt`. The sorting version was slower: 31–32 µs per
part against 28–29 µs for the one-pass top three (warm `dayNN --bench` on the real input, the Rattle compiler at `-O3` without proofs in x86-64 Docker under Rosetta, old and new builds alternating, 2026-12-19, load 3.0–3.7; a proxy, not the proved builds on the VM); `rustc -O` agrees (36–38 µs against
32–37 µs).

## Rattle notes

- `HashMap` is the dialect's "loose" version (`std::lang::rust`), which has no laws, so Rattle
  proves the program safe but nothing about the ranking. The ranking is a function pointer
  (`fn((usize, i64), (usize, i64)) -> bool`), which the dialect accepts.
- The tests embed the example as a `#[cfg(test)] const`, since Rattle has no `include_str!`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the sorting version got a verdict, so
  Rattle proved it safe (no undefined behaviour) with no contract and no proof by hand. The top-three
  version builds with the Rattle compiler without proofs (`scripts/local.sh`), its tests pass there
  and both answers match `data/answers.txt`; the proved build (`scripts/check.sh`, 2026-12-19) gives a verdict, its tests pass under `rattle_test`, and every answer matches.
- Run time on the real input: 1 ms for the whole process with the sorting version, one run on a
  32-vCPU x86-64 cloud VM. Under Rosetta (`scripts/local.sh`, three runs, load about 4.4) both
  versions take 21–22 ms, which is the start-up floor there; provisional, not a benchmark.
