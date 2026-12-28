# Day 5: Rhythmic Factory (Rattle)

Solution: [`day05/src/main.rt`](../day05/src/main.rt) · other languages:
[Rust](../../rust/docs/day05.md), [Go](../../go/docs/day05.md), [Swift](../../swift/docs/day05.md),
[Kotlin](../../kotlin/docs/day05.md), [Python](../../python/docs/day05.md),
[Elixir](../../elixir/docs/day05.md), [Elm](../../elm/docs/day05.md),
[Ruby](../../ruby/docs/day05.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A screen starts at 0; the input is a list of buttons: `[A]` appends the digits `A` (a displayed 0
is replaced), `[*A]` multiplies, `[/A]` divides rounding down, `[A->B]` replaces every occurrence of
the digits `A` with `B`, `[oct]` shows the octal digits of the value as a decimal number, `[bksp]`
drops the last digit (0 stays 0). Leading zeros after a replacement simply vanish (the screen shows
a number). Part one: the sum of the distinct values reachable in at most three presses, 0 included,
with no size limit. Part two: the sum of every value reachable in any number of presses, where the
screen shows at most four digits and a press whose result would not fit does nothing.

Decisions beyond the examples: a multi-digit `A` in `[A->B]` is replaced left to right without
overlaps (as `str::replace` does); `[/0]` and unknown tokens are malformed input (`Error::Input`);
a button whose number (or, for `[A]`, 10 to the number of its digits) does not fit a `u64` is
`Error::Unsupported` in both parts, as is a value or sum beyond `u64` in part one; no buttons at all
gives 0 (only 0 is reachable).

## The Rattle solution

The buttons parse into an enum; `[A]` keeps `a` and `shift` = 10 to the number of A's digits, so
appending is `value * shift + a` (leading zeros in `A` count, and a displayed 0 needs no special
case). One `press` applies a button with no display limit and returns `None` on `u64` overflow;
replace works on the decimal digits and parses them back, so leading zeros collapse. Part one
expands three levels from 0 with a `HashSet`, turning an overflow into `Error::Unsupported`. Part
two is a BFS over 0..=9999 with a `Vec<bool>`; a press that overflows or exceeds 9999 is skipped,
and the sum needs no overflow check. O(b · 10⁴) for b buttons in part two.

Best variant: best = reference, no `best.rt`. Times: [`docs/benchmarks.md`](../../docs/benchmarks.md).

## Rattle notes

- `HashSet`, `VecDeque`, an enum with a struct variant and `Vec<u8>` payloads, `str::find("->")`,
  `?` on `Option` and error-building closures for `ok_or_else` all work as in Rust.
- `Error::NoAnswer` is never built here (0 is always reachable) and carries `#[allow(dead_code)]`;
  Rattle accepts the lint attribute.
- The proved build (`scripts/check.sh`, compiler `3237c14`, `o3 = True`) gives a verdict with no
  contract and no proof by hand; its tests pass under `rattle_test` and both answers match
  `data/answers.txt`.
