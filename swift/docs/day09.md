# Day 9: Peaceful Parlor (Swift)

Solution: [`Day09.swift`](../Sources/AdventOfCode/Day09/Day09.swift) · tests:
[`Day09Tests.swift`](../Tests/AdventOfCodeTests/Day09Tests.swift) · other languages:
[Rust](../../rust/docs/day09.md), [Go](../../go/docs/day09.md),
[Kotlin](../../kotlin/docs/day09.md), [Python](../../python/docs/day09.md),
[Elixir](../../elixir/docs/day09.md), [Elm](../../elm/docs/day09.md),
[Ruby](../../ruby/docs/day09.md), [Rattle](../../rattle/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A board of obstructions and traces. A trace connects exactly two of its four neighbours, which must
connect back; obstructions and the edge of the board connect to nothing. The shape of many traces is
unknown. A known shape costs its print time multiplied by `1 + row + 1000 · column` (from 0).

- **Part one:** deduce the shapes that follow from the neighbours, step by step, and sum the cost of
  all traces with a known shape.
- **Part two:** complete the board so that all traces form one closed loop, and sum the cost of all.

All three examples have an answer for both parts. Without a real input the benchmark uses the largest
one, `09-3.txt`, for both. Errors:

- a board that contradicts itself: `noAnswer` in both parts;
- no single loop, more than one, or no trace at all: `noAnswer` in part two. In part one a board without
  traces, also an empty input, costs 0;
- a search that needs too many guesses: `unsupported`;
- rows of different lengths, a blank line inside the board, an unknown tile, a space: `malformed`.
  Empty lines around the board and `\r\n` are accepted.

The sum cannot overflow: one tile costs at most 13 · (rows + 1000 · columns), so an input would have to
be far larger than memory.

## Solution

- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md); the first solution,
  written before reading it, already had this design. It decides connections, not shapes. Each tile has
  two sets of sides: those that certainly connect, and those that still can. With two certain sides the
  others are ruled out; with only two possible sides both connect. A stack holds the tiles to check.
  - *Part two* adds the loop rule. Each end of a path of connected traces knows the other end, so
    joining two paths is O(1). The two ends must not connect to each other until the path holds every
    trace.
  - *Fallback search:* where nothing is forced, guess a connection, at the end of a path if there is
    one, and follow it up. After a contradiction, or after the first loop, take the guess back and rule
    that connection out. A second loop means `noAnswer`.
- **Naive:** each tile has a `Set` of shapes. Sweep the whole board, crossing out the shapes that do not
  fit any shape of a neighbour, until nothing changes. Part two tries the remaining shapes of the first
  undecided tile, and only a complete board is checked for being one loop. It collects every loop. Every attempt
  copies the board, so the number of attempts shrinks with its size; beyond that it refuses (`unsupported`), as it does on the real input. It shares the parser and the
  sum with the reference, so the tests check those against fixed answers.
- **Best = reference:** nothing we tried came near 1.5× (see below).

Deduction is linear in the number of tiles; the search is exponential in the worst case. Two things keep
it in bounds, neither of which touches the real input:

- **A chessboard check before the search.** Every step of a loop changes the colour of the chessboard and
  the loop ends where it started, so it visits both colours equally often. A board with more traces of one
  colour has no loop. An empty 9 × 9 board took a minute without the check and takes 0.04 ms with it.
- **A limit of 2²⁰ guesses**, then `unsupported`. Two 7 × 7 rooms that pass the check together but have no
  loop took 10 s and are now refused after about 0.35 s. A guess looks only at the traces that were open
  before the first one, so a large wall between the rooms does not make it dearer (since 2026-12-28; before, 30 000
  columns of wall took some 30 s). The limit counts guesses, not time: guesses that decide very many traces each
  still cost more.

## What Swift brought

- **`OptionSet` fits the sides of a tile:** `possible[tile].subtracting(connected[tile])` reads like the
  rule, and is one operation on a byte. An `OptionSet` cannot be iterated, hence the list `Sides.each`.
- **Copy-on-write makes copying a board for each guess easy to write, but the first write copies the
  whole array.** The search instead logs every change (an enum with associated values) and undoes the
  log back to the guess. There is one copy of the state, and the guesses are an array, so neither the
  heap nor the call stack grows with a copy per guess.
- **Structs with `mutating` methods** keep that state in one place, without a class or `inout` arguments.
- **`"\r\n"` is one `Character`,** so the parser works on `input.utf8`. A border of obstructions around
  the board removes every check for the edge.

## Measurements

One call on the real input, parsing included, `bench 9`. Swift 6.4, Apple M4 Pro, load average 8–36
(other agents running), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive | 13.5 ms | refuses |
| **reference** | **1.10 ms** | **1.16 ms** |

Measured apart: an empty 100 × 100 board, where the search has to find two loops, took about 17 ms.

In a profile about 40 % of the samples were in `followUp`, the loop that applies the rule.
Bounds checks are not the reason (next section).

## Rejected attempts

Each compared with the reference in the same session (1.17–1.28 ms, load about 5):

| Attempt | Part one | Part two |
|---|---|---|
| visiting only the sides in a set (a custom iterator over the bits) | 1.14 ms | 1.18 ms |
| no log of changes (not usable, only to see its cost) | 1.14 ms | 1.19 ms |
| the same, with `connect` and `ruleOut` inlined | 1.17 ms | 1.23 ms |
| skipping a finished tile early | 1.12 ms | 1.17 ms |
| neighbours from an array of offsets instead of a `switch` | 1.20 ms | 1.27 ms |
| `-Ounchecked` (no overflow or bounds checks) | 1.09 ms | 1.13 ms |

Not tried: lookup tables over shape masks, which made Go's best version faster.

## Tests

`make test FILTER=Day09Tests`: the examples, also with `\r\n` and empty lines around; empty boards with
one loop, several and none; two separate loops; contradictions; boards without traces; malformed boards;
thousands of guesses on a 100 × 100 board. Then two seeded random tests:

- 600 boards drawn from a known loop (2 × 2 blocks joined along a random tree) with 40–100 % of the
  shapes hidden. The versions must agree, and an answer to part two must be the cost of that loop,
  which the test computes itself;
- 2000 small boards of random tiles, most of them without a loop.

On the real input propagation alone may finish, so the search is tested on these boards. Checked by
breaking the code: no guessing, stopping at the first loop, not trying the other choice after a guess,
not restoring the path ends, the possible sides or the number of connections, and allowing small loops.
Each made the random tests fail.
