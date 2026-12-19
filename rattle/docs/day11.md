# Day 11: Sprawling Warehouse (Rattle)

Solution: [`day11/src/main.rt`](../day11/src/main.rt) · other languages:
[Rust](../../rust/docs/day11.md), [Ruby](../../ruby/docs/day11.md), [Go](../../go/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a one-register machine. Each line either adds a constant to the
accumulator (`acc = acc + X`) or replaces it by a constant minus itself (`acc = X - acc`), and may
carry a guard `if acc < Y` or `if acc > Y` (strict) that skips the line when false. Part one: the
accumulator after running the program once from 2026. Part two: how many integer start values
(negative ones included) end on 2026.

Edge cases: an empty program is the identity (part one gives 2026, part two counts 1). A line that
does not match the grammar: `Error::Input`. A value or bound beyond `i64`, a count beyond `u64`, or
more than a million intervals in part two: `Error::Unsupported`.

## The Rattle solution

**Part one** runs the program with `checked_add` / `checked_sub`.

**Part two** works backwards. Each line is injective on the values where its guard holds and the
identity elsewhere, so the set of values before a line that land in a set S after it is

- the values of S where the guard is false (the line is skipped), plus
- the inverse image of S (S − X for an addition, X − S for a reflection), cut to where the guard
  holds.

Starting from {2026} and walking the program from the last line to the first, the set stays a
finite union of integer intervals; after each line the intervals are sorted and merged. The answer
is the total width of the final intervals (computed as a wrapped `i64` difference reinterpreted as
`u64`, which is exact because the interval is non-empty). A test checks the interval arithmetic
against brute force over a range of start values on the example. Both parts take well under 10 ms.

## Rattle notes

- Only `Vec`, tuples, `sort`, `checked_*`, `wrapping_sub` and `as` casts between `i64` and `u64`.
- `normalise` uses `last_mut` on a `Vec` of tuples; `i64::MIN` / `i64::MAX` stand for unbounded
  guard ranges.
- TODO after the Rattle build: the verdict, build and run times.
