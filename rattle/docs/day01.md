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
an integer stops with `Error::Input` through `map_err` and `?`), turn the map into `(count, id)`
pairs and sort them:
part one by count descending and then ID ascending, part two by the tuple's natural order. The
product of the first three uses `checked_mul` with `ok_or_else`. O(n + k log k) for n lines and k distinct IDs.

The file is in the Rust dialect, so it is plain Rust apart from the first line: the same code
compiles with `rustc` (`scripts/rustc-check.sh 01`), which checks the logic against the examples and
the accepted answer before the Rattle compiler sees it.

## Rattle notes

- `HashMap`, `sort_by` and `Ordering::then` are the dialect's "loose" versions
  (`std::lang::rust`), which have no laws, so Rattle proves the program safe but nothing about the
  order.
- The tests embed the example as a `#[cfg(test)] const`, since Rattle has no `include_str!`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 1 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM;
  provisional, not a benchmark.
