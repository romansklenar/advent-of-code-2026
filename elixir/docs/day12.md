# Day 12: Unfathomable Workshop (Elixir)

Solution: [`day12.ex`](../lib/aoc/day12.ex), [`day12/best.ex`](../lib/aoc/day12/best.ex) · tests:
[`day12_test.exs`](../test/aoc/day12_test.exs) · other languages: [Rust](../../rust/docs/day12.md),
[Go](../../go/docs/day12.md), [Swift](../../swift/docs/day12.md), [Kotlin](../../kotlin/docs/day12.md),
[Python](../../python/docs/day12.md), [Elm](../../elm/docs/day12.md), [Ruby](../../ruby/docs/day12.md),
[Rattle](../../rattle/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input lists rooms, each with a one-character name and two square diagrams of the same side n. The **recursive** one
is made of room names, the **mundane** one of walls and floor, with an opening in each side. The map starts as the
recursive diagram of room `T`. Eight times every name on it is replaced by that room's recursive diagram, at last by its
mundane one. The answer is the fewest steps (up, down, left, right) from the leftmost to the rightmost column of that
map, which is n¹⁰ cells wide. There is only part one.

Errors, as in Swift and Kotlin:

- no rooms at all (also an empty input), or no way across: `:no_answer`;
- text before the first room, a bad title, no room `T`, an unknown or repeated name, a cell other than `#` and `.`,
  diagrams that are not all squares of one odd side: `:malformed`;
- a room on the map that can be crossed through an opening off the middle of a side (see below): `:unsupported`.

Blank lines, blanks around a line and `\r\n` do not matter. A name is one byte.

**Difference from the other ports:** distances are exact integers, so a way beyond 64 bits is an answer, as in Ruby.
Rust, Go, Swift, Kotlin and Rattle refuse it.

## Solution

- **Naive:** draws the map as a `Map` from cell to content and searches it breadth-first from the whole left column. It
  works out the size first and refuses more than half a million cells before it draws anything, so with eight
  expansions it only answers for diagrams of a single cell. Every version therefore takes the number of expansions as
  a second parameter, which the tests lower.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A cell is a block of level 0, a
  mundane diagram a block of level 1, and a recursive diagram filled with blocks of one level is a block of the next.
  From outside, a block is only the steps between the doors in the middle of its sides. They come from Dijkstra over
  the doors of the n² blocks inside, started from three doors, as the way back is as long. Only the rooms that `T`
  contains on a level are measured.
- **The check:** four doors describe a block only if no other opening on its border leads to one more opening there. A
  search from each such opening finds out, as in Kotlin; most other ports use a union-find. Dead ends are fine.
- **Best:** the same blocks and the same check (`describe/3`), about 1.5 times faster, with three changes to the
  searches. The ways between the doors of a block are listed once for all of them; two doors that face each other are
  one, named by a number; and a plain list of doors to visit replaces the priority queue. A door goes on the list again
  when a shorter way to it turns up.

Cost of the reference: levels × rooms × three searches over 4n² doors, each with a priority queue. The list has a
worse bound (doors × ways between them), which a hostile schematic might approach; mazes have few loops.

## What Elixir and the BEAM brought

- **A map as a grid** serves every level: the content of a cell, a name or a `.`, is the key of the block to put there.
  So `measure/3` does not know whether it measures a mundane or a recursive diagram.
- **`:gb_sets` as the priority queue:** tuples compare element by element, so `{steps, door}` sorts by steps. It is a
  balanced tree that looks for the element before it inserts it, and there is no way to lower a priority: a door may
  wait several times, and all but the first are skipped.
- **No arrays:** every lookup of a door is a search in a hash map. Together with the tree this is the likely reason why
  the reference is far slower than in Kotlin; that was not measured on its own.

## Measurements

One warm call on the real input, parsing included. Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, versions in turns, two
rounds, load average 7 to 9 (other work running), so **provisional**:

| Version | Time | First call |
|---|---|---|
| reference | 119–121 ms | 129–137 ms |
| **best** | **78–82 ms** | 92–95 ms |

How the reference got there:

- about 500 ms at first. A profile (`:tprof`) showed that inserting into `:gb_sets`, with its test for membership, took
  over a third of the time;
- 228–231 ms without the doors already reached (`Enum.reject/2` in `search/4`), which halved the insertions;
- 119–121 ms with only the doors through which a block is entered: crossing a block and stepping into the next one is
  one move. The idea comes from a public solution ([`community.md`](community.md)). **No other port's reference does
  this,** so against them this step is a gain of the algorithm, not of the language.

On the benchmark VM ([`benchmarks.md`](../../docs/benchmarks.md)) the reference takes 224 ms and best 151 ms, 1.48×:
just below the 1.5× we ask for, but it saves 73 ms, so it stays.

The steps on the way to the best version were measured against the second of these references (load average 9 to 10):

| Variant | Time |
|---|---|
| a list in place of the priority queue, nothing else | 158–160 ms |
| and facing doors as one, still named by tuples | 108–125 ms (one of two runs not steady) |
| and the ways listed once, still named by tuples | 135–161 ms (one of two runs not steady) |
| **and the ways listed once, doors named by numbers** | **87 ms** |

## Rejected attempts

- **Tuples as names of doors** in the best version: it would save the arithmetic in `number/2`, but costs about half the
  speed. Listing the ways first pays only with numbers.
- **Not tried:** cutting dead ends and joining corridors before the search, as Swift's notes suggest; leaving out the
  check on levels where the rooms connect the same doors as one level below; numbered doors without listing the ways.

## Tests

`make test FILTER=day12`: the example with zero (40 steps, from the puzzle), one, two and eight expansions; rooms of a
single cell; a straight way, also far beyond 64 bits; no way across; openings off the middle, refused where they connect
and fine as dead ends or in an unused room; blank lines, indentation and `\r\n`; empty and malformed input, also invalid
UTF-8; 790 seeded random schematics at zero to two expansions and 60 of more than 32 rooms, where an answer must be the
naive one and answers, blocked maps and refusals must all be common; the real input without expansions against the
naive version; the accepted answer.

Checked by breaking the code:

- a step between rooms that costs two, in the reference: nine tests fail;
- no check of the openings: the four tests with openings off the middle fail, two of them random;
- one search too few: seven tests fail;
- a list that never improves a door already reached: only the two random tests fail. The accepted answer passes, as the
  mazes have too few loops to notice.
