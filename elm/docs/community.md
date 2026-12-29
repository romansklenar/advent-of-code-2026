# Public Elm solutions of Advent of Code 2026

What others did in Elm this year, read on 2026-12-28 and compared with this port. Read only: nothing was run or
copied, so there are no measurements of their code here. Found through GitHub's repository and code search; there may be
more.

| Repository (commit) | Days in Elm | What it is |
|---|---|---|
| [Janiczek/advent-of-code](https://github.com/Janiczek/advent-of-code) (`1c7ac8e`) | 1–8, part one of 10 | plain solutions, with his own helpers and community packages |
| [abd0-omar/aoc-2026-in-elm](https://github.com/abd0-omar/aoc-2026-in-elm) (`ab7c8f6`) | both parts of 1–5, others begun | plain solutions, a runner on Node |
| [einarwh/advent-of-code](https://github.com/einarwh/advent-of-code) (`d513d6d`) | 1–4 and 6 | animated in the browser; days 2 to 4 were read |

We found nobody with days 9 and 12 or part two of days 10 and 11 in Elm, so for those there is no comparison.

## Where the approach differs

All three solve their own input: they trust its shape and stop with `Debug.todo`, or go on with a default, where it is
different. This port refuses with one of three errors, which explains a good part of its length.

| Day | Others | Here |
|---|---|---|
| 1 | Janiczek sorts all counts by the count alone. Of equal counts the smaller ID wins, as `Dict.toList` is sorted and `List.sortBy` stable. In abd0-omar's part one the larger ID wins | the smaller ID is part of the sort key |
| 2 | part two walks from colour to colour in the fixed order of preference (Janiczek, einarwh) | a closed form |
| 2 | Janiczek has a custom type for the colours, with functions to and from a number | the number itself, named by a type alias |
| 3 | part two pairs a tree with every tree on one side and looks up the other two corners in a tree-shaped map; Janiczek finds squares several times and removes the repetitions in a `Set` | one side only, so each square comes once; cells are read with `String.slice` |
| 4 | Janiczek cuts the barcode into groups and transposes them; einarwh merges a pattern with one group after another, step by step on the screen | one instruction after another through `String.slice` |
| 5 | both keep the digits to append as a number, so `[05]` after a 3 would give 35 | digits stay text, which gives 305 |
| 6 | Janiczek keeps the IDs as text and fills the grid from two edges with coordinates in a `Dict` | IDs are numbers, the grid is a list of rows |
| 7 | Janiczek keeps the names that lead to the wanted one and solves a dense matrix of `Float`, once for x and once for y, then rounds | sparse and with exact fractions, x and y at once |
| 8 | Janiczek computes the step with `sqrt` and `ceiling` | an integer binary search |

On inputs like the real ones these give the same answers. `Float` on days 7 and 8 is shorter and probably fast enough;
the shared reference avoids it on purpose, to be exact on every input that it accepts.

## Style

- **Packages.** Janiczek uses `Dict.Extra`, `List.Extra`, a grid, dictionaries that also look up by value, and numbers
  in other bases. That removes most helpers from his files. This port started with `elm/core` alone, like the other
  languages here, and took over `elmcraft/core-extra` on 2026-12-29 (see below).
- **Annotations inside `let`.** Janiczek writes the type of nearly every local value. It helps where a pipeline changes
  the type on the way.
- **One template per day.** His files have the same sections (types, parse, compute, tests, boilerplate), so a reader
  finds things at once. The fixed order in our README has the same purpose.
- **Running it.** abd0-omar's runner is built like ours: a `Platform.worker`, one port in, one port out, a script in
  Node. Two people came to it independently, as Elm has no other way to run without a page.
- **Pictures.** einarwh turns each solution into an `update` that does one step. The model of an Elm program suits that
  well, and none of the other ports here could show their search so easily.

## What we took over

- **`core-extra` and shared modules** (2026-12-29), for readability: the comparison above shows how many helpers they
  save. What changed, and what it cost: [`lessons.md`](lessons.md), section 9.
- Nothing in the algorithms: what is shorter elsewhere relies on the shape of the input or on `Float`, which this port
  rules out.
