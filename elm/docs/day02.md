# Day 2: Fulminating Farmland (Elm)

Solution: [`Day02.elm`](../src/Day02.elm) · tests: [`Day02Test.elm`](../tests/Day02Test.elm) · other languages:
[Rust](../../rust/docs/day02.md), [Go](../../go/docs/day02.md), [Swift](../../swift/docs/day02.md),
[Kotlin](../../kotlin/docs/day02.md), [Python](../../python/docs/day02.md), [Elixir](../../elixir/docs/day02.md),
[Ruby](../../ruby/docs/day02.md), [Rattle](../../rattle/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Waypoints along a line repeat six colours, `r o y g b v`, and a robot starts on a red one. The input is a program of
colour letters. Each sends the robot forward to the next waypoint of that colour: 1 to 5 waypoints, or a whole lap of 6
for the colour it stands on. Part one: the total distance. Part two: the same letters in another order, in which the
robot always takes the remaining instruction that moves it furthest; the total distance again.

The contract is the one every port shares:

- space, tab, `\n`, `\r` and form feed are skipped anywhere, so the final newline is no instruction;
- an empty program travels 0 in both parts;
- any other character is `Malformed`, also a capital letter, a vertical tab, a NUL or a no-break space.

## Solution

A colour is its place in the pattern, from red = 0 to violet = 5.

**Part one**

- **Naive:** goes from one waypoint to the next until the colour matches, and counts.
- **Reference:** adds up `(to − from − 1) mod 6 + 1` over neighbouring instructions, with red put before the first.
  O(n).

**Part two**

- **Naive:** the rule taken literally. Before every move it walks to the next waypoint of each remaining instruction,
  takes the furthest and removes it. The six colours lie at six different distances, so there are no ties. O(n²), so
  it refuses more than 10 000 instructions as `Unsupported` before it starts, the same limit as in Swift and Kotlin.
- **Reference:** a closed form. Nothing is further than a lap, so the robot uses up red first. The next furthest colour
  is always the one just behind, so it goes on through violet, blue, green, yellow and orange, using up each one
  present, and never passes red again. Every move is a lap less the steps back, and those add up to the way from red
  back to the lowest colour `c` other than red:

  > **6n − (6 − c)** for n instructions, or **6n** when there is nothing but red.

  Example: `rybryb` has n = 6 and c = 2 (yellow), 36 − 4 = 32. O(n).

**Best = reference** in both parts: they take under 0.1 ms.

The versions share only the parser, which the tests with fixed answers and errors check.

## What Elm brought

- **`List.map2 distance (red :: program) program` is the pairing of neighbours.** `map2` stops at the end of the shorter
  list, so the extra element needs no care, and an empty program gives an empty sum by itself.
- **`modBy` is the floored remainder**, so a step back, or the same colour, needs no correction. `remainderBy` has the
  sign of the dividend and is wrong here.
- **`case` on a `Char` is the colour table**, and its last branch is the validation.
- **`Text.words` does not fit this day.** It skips every character up to the space, so also a NUL and a vertical tab.
  The day has its own `isBlank` with the five characters of the shared contract.
- **No `Checked`:** the distance is at most 6 per character of the text, far below 2⁵³ for any text that fits in memory.

## Measurements

One warm call on the real input, parsing included, on the quiet VM of [`docs/benchmarks.md`](../../docs/benchmarks.md)
(Node 26.15.1, one version after another):

| Version | Part one | Part two | First call | After elm-optimize-level-2 |
|---|---|---|---|---|
| naive | 95.0 µs | 51.6 ms | 6.90 ms / 66.9 ms | 79.4 µs / 36.6 ms |
| **reference** | **89.7 µs** | **119 µs** | 5.26 ms / 5.23 ms | 82.7 µs / 71.3 µs |

Variants compared with the reference during development, so given only as ratios:

| Variant | Part | Against the reference |
|---|---|---|
| parsing alone | both | most of either part |
| one `String.foldl` over the text, no lists | one | about 2× faster |
| one `String.foldl` over the text, no lists | two | 2 to 3× faster |

Made-up programs of random colours, one first call each: 100 000 instructions take 60.0 ms and 63.0 ms, and the
naive part two takes 5.56 s at its limit of 10 000.

## Rejected attempts

- **One `String.foldl` over the text** that skips blanks, looks up the colour and keeps the running total (part one), or
  the count and the lowest colour (part two). It is two to three times as fast, but saves only microseconds, far below
  the 10 ms from which a best version counts, and it mixes parsing with solving. A likely reason is that it builds no
  lists: in a profile of the reference of part one, `_List_Cons` and `Ok` have 18 % of the samples. The variant itself
  was not profiled.
- **Sorting the moves in the naive part two** (`List.sortBy .travelled` before every move) was the first version. Its
  call took about twice as long as one pass that keeps the furthest move.
- **`List.member letter [ ' ', '\t', … ]` for the blanks** reads better than five `==`, but made both parts about twice as
  slow after elm-optimize-level-2, as `List.member` compares with the generic `_Utils_eq`.

## Tests

`make test FILTER=day02`: the examples from `data/examples` and those of the statement; one instruction, only red, an
empty and a blank program; blanks around and inside the program; malformed characters; the limit of the naive part two,
lowered to 6 through `naiveTwoWithin`, at it and one above; 120 000 instructions; both versions on every program of up
to five instructions and on 500 seeded random programs per part over one to four colours, some with a wrong letter; the
accepted answers.

Checked by breaking the reference or the parser; what fails is, among others:

- `remainderBy` for `modBy` in part one: the examples, red alone, the short and the random programs and the accepted
  answer;
- part two shortened by `c` instead of `6 − c`: the examples, single orange and violet, the short and the random
  programs, the accepted answer;
- the highest colour instead of the lowest: the examples, the short and the random programs and the accepted answer, but
  no single instruction;
- a vertical tab as a blank in place of the form feed: only the two tests of blanks and of the vertical tab.
