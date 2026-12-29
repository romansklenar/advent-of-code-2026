# Day 7: Lava Flows (Elm)

Solution: [`Day07.elm`](../src/Day07.elm) · tests: [`Day07Test.elm`](../tests/Day07Test.elm) · other languages:
[Rust](../../rust/docs/day07.md), [Go](../../go/docs/day07.md), [Swift](../../swift/docs/day07.md),
[Kotlin](../../kotlin/docs/day07.md), [Python](../../python/docs/day07.md), [Elixir](../../elixir/docs/day07.md),
[Ruby](../../ruby/docs/day07.md), [Rattle](../../rattle/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line places a named location: at fixed coordinates, at an offset from another location, or exactly halfway between
two others. Part one wants the position of `SHOVEL`, part two that of `X`, as `x,y`.

The puzzle calls the names unique, but the real input describes some locations more than once, and `X` has no line of
its own: it is only one end of a halfway line. So a line is an equation, not a definition, and the answer comes from all
of them together. Errors:

- a line of another form, a name not in capital letters, a coordinate beyond 2⁵³ − 1, or lines that contradict each
  other, also far from the wanted location: `Malformed`;
- a wanted location that is missing (also in an empty input), not uniquely determined, or not at whole coordinates:
  `NoAnswer`, as in Go, Ruby, Swift and Kotlin; Rattle calls the last case unsupported;
- a fraction whose top or bottom leaves the exact range on the way, or a definition or statement about more than 50 free
  locations, a limit of this port: `Unsupported`. The versions eliminate in different orders, so close to these limits
  one may answer where the other refuses. The real input stays well within both.

## Solution

Every line is an expression that equals zero: `p - Z`, `A + d - Z` or `A + B - 2Z`. Both coordinates have the same
factors, so one elimination solves both. Solving a statement for one location gives its *definition*, a point plus
multiples of other locations. The wanted location is uniquely determined exactly when its definition, brought up to
date, mentions no other location.

- **Naive:** Gauss-Jordan elimination. A new definition is put into all the earlier ones at once, so each line goes
  through all of them. It refuses more than 2 000 lines.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A new statement loses every
  location that has a definition and is then solved for one with the factor 1 or −1 if there is one. Earlier
  definitions are left stale and are brought up to date, in place, only when they are needed.
- **Best = reference**, as no variant was close to twice as fast. Both versions share the parser, the expressions and the fractions.

## What Elm brought

- **No rational type** in `elm/core` or core-extra. The module `Fraction`, a top and a bottom behind an opaque type with
  checked arithmetic, takes about 110 lines with its comments. Elm has no operators of our own, so
  `addMultiple factor definition expression` stands in for the formula.
- **The stack is a list.** `refresh` calls itself directly, so it becomes a loop. With one `|> Result.map` behind the
  call, a chain of 20 000 links still passed, but one of 100 000 overflowed the stack, so the test uses the latter.
- **`modBy 0` crashes**, so `commonDivisor` always gets a positive number as its second argument and stops before the
  rest is 0. Bottoms are always positive.
- **A `Dict` has a fixed order**, that of the names. It decides which location a statement is solved for, so the
  amount of work, and a possible overflow, are always the same. Swift and Kotlin take the order of the statement.

## Measurements

One warm call on the real input, parsing included, on the quiet VM of [`docs/benchmarks.md`](../../docs/benchmarks.md)
(Node 26.15.1, one version after another):

| Version | Part one | Part two | First call | After elm-optimize-level-2 |
|---|---|---|---|---|
| naive | 84.2 ms | 83.1 ms | 138 ms / 130 ms | 49.1 ms / 49.2 ms |
| **reference** | **9.31 ms** | **9.32 ms** | 36.5 ms / 35.5 ms | 6.97 ms / 6.87 ms |

Variants compared with the reference during development, so given only as ratios:

| Variant of part one | Against the reference |
|---|---|
| solved for the first location, whatever its factor | 1 to 7 % faster |
| a shortcut for whole numbers in `add` and `multiply` | 15 to 21 % faster |
| parsing alone | about a fifth of it |

In a profile, warm-up included, `_Utils_cmp`, the generic comparison that every step through a `Dict` calls, has the most
samples, 21 %. A chain of n offsets followed n times by the same true line about its two ends takes about linear time.

Halfway lines about free locations fill the definitions up, with factors that stay small, so the range does not stop
them. Without a limit, four times as long with 400 free locations per definition as with 200, for the same 100 kB. The
limit of 50 keeps the worst input found (96 kB: 2 700 copies of a definition with 46 of them, all made stale and then
read) to some seconds; a worse one may exist. Halfway lines between random locations, from 200 lines up, all left the
exact range soon; whether 64 bits would do was not tried.

## Rejected attempts

- **Solving for the first location** was 1 to 7 % faster, within the noise. The rule of ±1 stays: it is the shared
  algorithm and keeps whole factors whole.
- **A shortcut for whole numbers** was 15 to 21 % faster, too little for two more branches.
- **Comparing fractions with `==`** to find the factor ±1 was 11 to 16 % slower than matching the two parts.
- **A limit of 100** let a smaller made-up input take more than twice as long.

## Tests

`make test FILTER=day07`: both examples (`07-2.txt` is our own; the puzzle has none for part two); lines read in every
direction; cycles, also with thirds; halves on the way and as a result; locations that are missing or not determined; a
location twice in one line; repeated lines that agree or contradict each other; blanks and malformed lines; both ends of
the exact range, doubling and halving chains beyond it, a sum of fractions whose common denominator is; chains of 20 000
offsets backwards and shuffled, one of 100 000 in the worst order, and one with the repeated line above; statements
about 50 and 51 free locations; 2 000 seeded random inputs, some with a false line, on which both versions agree, and 2
000 on which an answer must be the place the lines were made from; the accepted answers.

Checked by breaking the code:

- the wanted definition is not brought up to date at the end: the example of part two, a halfway line, the random inputs
  and the accepted answers fail;
- stale definitions are used for new lines: the tests run out of memory, most likely as definitions form a circle;
- no check that the location is unique, in both: a test of undetermined locations and the random inputs fail;
- contradictions ignored in both: only fixed answers fail, as the versions still agree;
- a plain `+` in `add`: the test of a sum beyond the range fails. Plain products there fail only the test of 3¹⁰ths and
  2²⁰ths, which a review added. A plain `*` in `multiply` fails none, probably because every product is then added to
  something and `add` checks most of its numbers again.
