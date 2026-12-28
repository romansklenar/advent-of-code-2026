# Day 6: Obscured Airfield (Rattle)

Solution: [`day06/src/main.rt`](../day06/src/main.rt) · other languages:
[Rust](../../rust/docs/day06.md), [Go](../../go/docs/day06.md), [Swift](../../swift/docs/day06.md),
[Kotlin](../../kotlin/docs/day06.md), [Python](../../python/docs/day06.md),
[Elixir](../../elixir/docs/day06.md), [Elm](../../elm/docs/day06.md),
[Ruby](../../ruby/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line names a light and the lights it is wired to (`id-a,b,c`). Wires are undirected, and a
light may have no line of its own. Together the wires form a square n x n grid. Part one asks for
the ID of the light in the middle. Part two turns, flips and shifts the grid so that lights 1, 2 and
3 sit at three coordinates given in the puzzle text, then asks for the coordinates `x,y` of another
light named there. The anchors (`(id, (x, y))`) and the wanted ID are constants in the code. The core function takes
them as parameters, so the example can use its own.

Edge cases:

- Wires that do not form exactly a square grid of side 2 or more: `Error::Input`.
- An even side has no middle light: `Error::NoAnswer`.
- A missing light, or anchors that no placement meets: `Error::NoAnswer`.
- Two placements that put the wanted light in different places would be `Error::Unsupported`.

## The Rattle solution

A grid has exactly four lights with two wires, its corners. A BFS from one corner A gives each
light's `row + col`; a BFS from a corner B at distance n - 1 gives `row + (n - 1 - col)`, and the
two solve for row and column. The layout is then checked: every light on its own cell, every wire
of length one and 2n(n - 1) wires in all, which together mean the wires are exactly the grid.
Part one reads the middle cell. Part two tries the 8 turns and flips of the axes; light 1 fixes
the shift, and a placement counts only if it also puts lights 2 and 3 on their anchors. O(n²) time
and memory.

Best variant: best = reference, no `best.rt`. Times: [`docs/benchmarks.md`](../../docs/benchmarks.md).

## Rattle notes

- The collections used are `HashMap` (with `entry`), `VecDeque`, and `sort` with `dedup`.
- A small `gap` helper gives the distance between two indices instead of `abs_diff`.
- The proved build (`scripts/check.sh`, compiler `3237c14`, `o3 = True`) gives a verdict with no
  contract and no proof by hand; its tests pass under `rattle_test` and both answers match
  `data/answers.txt`.
