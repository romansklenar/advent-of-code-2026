# Day 5: Rhythmic Factory (Rattle)

Solution: [`day05/src/main.rt`](../day05/src/main.rt) · other languages:
[Rust](../../rust/docs/day05.md), [Ruby](../../ruby/docs/day05.md), [Go](../../go/docs/day05.md)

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

The buttons are parsed by hand into an enum. `[A]` is stored as `a` and `shift` = 10 to the
number of A's digits, so appending is `value * shift + a`: leading zeros in `A` count, and a
displayed 0 needs no special case. One `press(button, value) -> Option<u64>` applies a button with
no display limit and returns `None` on `u64` overflow (checked arithmetic throughout). Replace and
octal work on a digit buffer from one `digits_of(value, base)` and parse it back, so leading zeros
collapse. Part one expands three levels from 0 with a `HashSet` and turns any overflow into
`Error::Unsupported`. Part two is a BFS over 0..=9999 with a `Vec<bool>` and a `VecDeque`; a press
that overflows or exceeds 9999 is skipped, and its sum (at most 10⁴ values below 10⁴) needs no
overflow check. O(b · 10⁴) for b buttons in part two; the whole process
(both parts) takes under 10 ms with `rustc -O`.

## Rattle notes

- `HashSet`, `VecDeque`, an enum with a struct variant and `Vec<u8>` payloads, slice equality
  (`d[i..j] == from[..]`), `str::find("->")`, `iter().all(u8::is_ascii_digit)`, `?` on `Option`
  inside `value_of` and `press`, and closures `bad` and `too_big` that build the errors for
  `ok_or_else`.
- `Error::NoAnswer` is never built here (0 is always reachable) and carries `#[allow(dead_code)]` to
  keep the shared `Error` shape warning-free; Rattle accepts the lint attribute.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 2 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM;
  provisional, not a benchmark.
