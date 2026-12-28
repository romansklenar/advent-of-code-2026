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
- **Best = reference**, as a part takes under 10 ms. Both versions share the parser, the expressions and the fractions.

## What Elm brought

- **No rational type**, and none may come from a package. `type Fraction = Fraction Int Int` with `add`, `multiply` and
  `negativeReciprocal` takes about 70 lines with its comments. Elm has no operators of our own, so
  `addMultiple factor definition expression` stands in for the formula.
- **The stack is a list.** `refresh` calls itself directly, so it becomes a loop. With one `|> Result.map` behind the
  call, a chain of 20 000 links still passed, but one of 100 000 overflowed the stack, so the test uses the latter.
- **`modBy 0` crashes**, so `commonDivisor` always gets a positive number as its second argument and stops before the
  rest is 0. Bottoms are always positive.
- **A `Dict` has a fixed order**, that of the names. It decides which location a statement is solved for, so the
  amount of work, and a possible overflow, are always the same. Swift and Kotlin take the order of the statement.

## Measurements

One warm call on the real input, parsing included, `scripts/aoc.js bench --one`, four runs of the reference, one of
the naive version (before the limit of 50). Node 26.15.1, Elm 0.19.3, Apple M4 Pro, load average 10 to 16 (other work
running), so **provisional**; some runs did not become steady within 20 s:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 36.9 ms | 44.0 ms | 56 ms |
| **reference** | **3.6–4.4 ms** | **3.6–3.8 ms** | 11–18 ms |

Variants of part one, run in turns with the reference, two earlier rounds, load average 9.7 to 11.3:

| Variant | Round one | Round two |
|---|---|---|
| **the reference itself** | **3.72, 3.83 ms** | **4.83 ms** |
| solved for the first location, whatever its factor | 3.57 ms | 4.76 ms |
| a shortcut for whole numbers in `add` and `multiply` | 3.15 ms | 3.82 ms |
| parsing alone | 0.79 ms | 0.90 ms |

So parsing takes about a fifth of the time. In a profile, warm-up included, `_Utils_cmp`, the generic comparison that
every step through a `Dict` calls, has the most samples, 21 %.

Made-up inputs, load average about 10, one run each. A chain of n offsets followed n times by the same true line about
its two ends takes about linear time: 3.7 ms for n = 500 (naive 97 ms), 47 ms for 5 000, 425 ms for 40 000.

Halfway lines about free locations fill the definitions up, with factors that stay small, so the range does not stop
them. Without a limit, 100 kB of them took 5.6 s with 200 free locations per definition and 23.5 s with 400. With the
limit of 50, the worst input found (96 kB: 2 700 copies of a definition with 46 of them, all made stale and then read)
took 5.1 s; a worse one may exist. The naive version took 3.1 s on 48 kB of the same kind. Halfway lines between random
locations, from 200 lines up, all left the exact range within 1.4 s; whether 64 bits would do was not tried.

## Rejected attempts

- **Solving for the first location** was 1 to 7 % faster, within the noise. The rule of ±1 stays: it is the shared
  algorithm and keeps whole factors whole.
- **A shortcut for whole numbers** was 15 to 21 % faster, too little for two more branches.
- **Comparing fractions with `==`** to find the factor ±1 was 11 to 16 % slower than matching the two parts.
- **A limit of 100** let a made-up input of 74 kB take 12.4 s.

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
