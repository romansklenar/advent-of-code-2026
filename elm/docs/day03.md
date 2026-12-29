# Day 3: Foggy Forest (Elm)

Solution: [`Day03.elm`](../src/Day03.elm) · tests: [`Day03Test.elm`](../tests/Day03Test.elm) · other languages:
[Rust](../../rust/docs/day03.md), [Go](../../go/docs/day03.md), [Swift](../../swift/docs/day03.md),
[Kotlin](../../kotlin/docs/day03.md), [Python](../../python/docs/day03.md), [Elixir](../../elixir/docs/day03.md),
[Ruby](../../ruby/docs/day03.md), [Rattle](../../rattle/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a map of trees (`#`) and ground (`.`). Count the squares, of any size, with a tree at each of their four
corners. Part one: only squares parallel to the map. Part two: squares at any rotation, their corners still on cells.

Blank lines, spaces around a row and `\r\n` do not matter. A map without trees has 0 squares. Errors:

- no rows at all, also an empty input: `NoAnswer`;
- rows of different lengths, or a character other than `#` and `.`: `Malformed`;
- more than 200 million pairs of trees to try (see below): `Unsupported`.

This is the contract of Swift and Kotlin with one difference: they have no limit, so they also answer for huge dense
maps.

## Solution

In each version both parts are one function that takes the rotation, `Upright` or `Any`.

- **Naive:** takes every two trees as opposite corners. They fix the square, and its other two corners are cells only if
  the steps down and right between the trees have an even sum. Looks these up in a `Set` of positions. A square has two
  diagonals, so the count is halved. Part one keeps the diagonals that go as far down as sideways. O(t² log t) for
  t trees; it refuses more than 3 000 trees. It counts by another rule than the reference and shares only the parser.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Walking round a square, each side
  is the previous one turned by 90°, so exactly one of the four goes right and not up. Pair the trees at both ends of
  such a side, from the sorted tree columns of each row, and look up the other two corners in the map. Part one allows
  only sides within a row. Sides whose square would leave the map at the left or at the bottom are not tried.
  - *Pairs of rows:* the other ports take a tree and go through the rows below it. Here the outer loop goes over pairs
    of rows, and both lists of columns are walked once, side by side. A list has no access by index, so starting again
    for each tree would skip the same columns over and over in a wide map.
    The lists are walked with `List.Extra.dropWhile` and a fold; only the innermost loop is written out.
  - *Limit:* before the search, the number of trees in the upper row times those in the lower one (or the longest side
    that still fits, if that is less) is summed over all pairs of rows. This upper bound is coarse: 800 × 113 full
    of trees is refused, though its mirror image 113 × 800 takes 9.59 s, and so is 316 × 316 with 30 % trees.
- **Best = reference:** no variant was twice as fast without losing on full maps.

## What Elm brought

- **`String.indexes "#" line`** is the sorted list of a row's trees; no loop over characters is needed.
- **The rows stay strings.** `String.slice column (column + 1) line == "#"` looks up a cell, as Elm has no access to a
  character by its index. This beat an `Array` of `Bool` and a `Set` of positions (below).
- **A negative index counts from the end** in `String.slice`, so column −2 would read the other side of the map. The
  bound at the left edge prevents it, and the tests notice when it is missing.
- **`rows |> … |> allPairs below` is not a loop.** The draft had the recursion at the end of a pipeline, which overflows
  the stack on a tall map; it was rewritten as a direct call before it ran.

## Measurements

One warm call on the real input, parsing included, on the quiet VM of [`docs/benchmarks.md`](../../docs/benchmarks.md)
(Node 26.15.1, one version after another):

| Version | Part one | Part two | First call | After elm-optimize-level-2 |
|---|---|---|---|---|
| naive | 52.0 ms | 144 ms | 66.9 ms / 156 ms | 43.4 ms / 134 ms |
| **reference** | **485 µs** | **15.1 ms** | 6.39 ms / 35.2 ms | 390 µs / 12.6 ms |

Variants compared with the reference during development, so given only as ratios:

| Variant | Part one | Part two | Full map, part two |
|---|---|---|---|
| for each tree, the rows below it | 1.1× slower | 1.6× faster | 1.4× slower |
| cells in an `Array (Array Bool)` | 3× slower | 1.3× slower | 1.4× slower |
| cells in a `Set ( Int, Int )` | 5× slower | 4× slower | 14× slower |

Made-up maps full of trees, one first call each, on the VM:

| Map | Part one | Part two |
|---|---|---|
| 185 × 185 | 166 ms | 5.12 s |
| 113 × 800, just under the limit | 352 ms | 9.59 s |
| 316 × 316 | 753 ms | refused after 64.0 ms |
| 1 × 100 000 | 32.0 ms | 31.0 ms |
| 100 000 × 1 | 246 ms | 246 ms |

In a profile of part two, warm-up included, 17 % of the samples are in `_Utils_cmp`, the generic comparison to which
Elm compiles `<` between two variables, numbers too. `min` calls it as well; an `if` gained nothing.

## Rejected attempts

- **For each tree, the rows below it**, as in the other ports: 1.6× faster in part two on the real input (measured
  without a limit), slower on a full map. It skips the start of each row again for every tree, so its work on wide maps
  has no bound as tight as the one above. That weighs more than the time.
- **A `Set` of positions or an `Array` of `Bool` for the cells:** slower everywhere, see above.
- **The innermost loop with `takeWhile` and `count`** of core-extra: 35.6 ms instead of 15.3 ms in part two.
- **`Grid.at` for the cells:** its tuple for each look-up made the full map of 113 × 800 take 13.06 s instead of 9.59 s.
- **`end - column <= 0` for `end <= column`,** to avoid `_Utils_cmp`: no gain here (35.3 ms with it, 35.6 ms without, both
  with `takeWhile`).

Not tried: bit masks by row, column and diagonal, as in Rust's best variant. They are 32 bits wide in Elm.

## Tests

`make test FILTER=day03`: the example; a tilted square in both mirror images that touches every edge of its map, and
the same with each edge cut off; a rectangle, a parallelogram, a rhombus and three corners; maps full of trees in six
shapes against a formula; blank lines, `\r\n`, empty input; ragged maps and unknown characters; the limit, lowered and
real; 500 seeded random maps of up to 9 × 9 cells per part; the accepted answers.

Checked by breaking the code:

- a tree paired with itself, or a side one step too short at the lower edge: the example, the full maps and others fail;
- the last corner on the wrong side: only tests of part two fail, among them the tilted squares;
- no bound at the left edge: see the note on `String.slice`. A bound that is one column too wide changes nothing, as
  column −1 is always empty: there the bound only saves time;
- no check of the row lengths: only the two tests of ragged maps fail.
