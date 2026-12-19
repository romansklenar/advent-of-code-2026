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

Both parts count the IDs in a `HashMap<i64, usize>`, turn it into `(count, id)` pairs and sort them:
part one by count descending and then ID ascending, part two by the tuple's natural order. The
product of the first three uses `checked_mul`. O(n + k log k) for n lines and k distinct IDs.

The file is in the Rust dialect, so it is plain Rust apart from the first line: the same code
compiles with `rustc` (`scripts/rustc-check.sh 01`), which checks the logic against the examples and
the accepted answer before the Rattle compiler sees it.

## Rattle notes

- `HashMap`, `sort_by` and `Ordering::then` are the dialect's "loose" versions
  (`std::lang::rust`), which have no laws, so Rattle proves the program safe but nothing about the
  order.
- The tests embed the example as a `#[cfg(test)] const`, since Rattle has no `include_str!`.
- TODO after the Rattle build: the verdict, build and run times.
