# Day 9: Peaceful Parlor (Elixir)

Solution: [`day09.ex`](../lib/aoc/day09.ex) · best: [`best.ex`](../lib/aoc/day09/best.ex) · tests:
[`day09_test.exs`](../test/aoc/day09_test.exs) · other languages: [Rust](../../rust/docs/day09.md),
[Go](../../go/docs/day09.md), [Swift](../../swift/docs/day09.md), [Kotlin](../../kotlin/docs/day09.md),
[Python](../../python/docs/day09.md), [Elm](../../elm/docs/day09.md), [Ruby](../../ruby/docs/day09.md),
[Rattle](../../rattle/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A board of obstructions and traces. A trace joins exactly two of its four neighbours, and they must join it back;
nothing leads into an obstruction or off the board. The shape of many traces is unknown. Each of the six shapes has a
base print time, multiplied by `1 + row + 1000 · column` (from 0).

- **Part one:** deduce the shapes that follow from the neighbours, step by step; sum the print time of all known ones.
- **Part two:** repair the board so that all traces form one closed circuit; sum the print time of all.

Errors, as in Swift and Kotlin:

- traces that contradict each other: `:no_answer` in both parts;
- no single circuit, or more than one: `:no_answer` in part two;
- a board without traces, also an empty input: 0 in part one, `:no_answer` in part two;
- rows of different lengths, an empty line inside the board, an unknown tile, a space: `:malformed`. Empty lines around
  the board and `\r\n` are accepted;
- a search that takes too long: `:unsupported`. The limit is this port's own (below).

## Solution

- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md); the first solution, written before
  reading it, already had this design. It decides sides, not shapes: a map holds for each trace the sides that are
  joined for certain and those still open. With two sides joined the others are cut; with only two left, both are
  joined. A stack holds the traces to look at again. That is part one.
  - *Part two* adds one rule: each end of a path of joined traces knows the other end, and as soon as the two are
    neighbours the side between them is cut, unless it is the last one the circuit needs. The real input needs no more.
  - *Search:* where nothing follows, take the first open side both ways and see what follows from each. A second circuit
    ends the search.
- **Naive, part one:** a list of possible shapes for each trace; sweeps over the whole board cross out those that fit
  no shape of a neighbour, until nothing changes.
- **Naive, part two:** draws the traces from the top left in every way that fits the neighbours, and only then follows
  each finished drawing to see whether it is one circuit. An empty 6 × 6 board takes it 0.4 s, so it refuses more than
  36 traces. It shares with the reference the parser and the sum, which tests check against fixed answers.
- **Best:** the same two rules on a mutable array, `:atomics`, with one number per tile: four bits for the open sides,
  four for the joined ones. It has no search; a board that needs one is solved again by the reference.

Deduction is linear in the number of tiles, the search exponential in the worst case. Two things bound it:

- **Chessboard colours.** Every step of a circuit changes the colour, so a board with more traces of one colour has no
  circuit. This is checked first.
- **500 000 steps.** A step is a trace looked at, whether by the rules or on the way to the next open side. Counting
  guesses, as Swift and Kotlin do, would not bound the time, as one guess can decide a whole board.

## What Elixir and the BEAM brought

- **The rules are patterns.** With the sides as two short lists, `{[_, _], open}`, `{[_], [side]}` and
  `{[], [side, other]}` are the cases of the rule, and whatever matches none is a contradiction. Nothing is counted.
- **Undoing a guess is free.** Both boards after a guess are new maps that share nearly everything with the old one:
  no log, no copy. The price is memory, as every open guess keeps its board (table below).
- **The best version gives that up:** `:atomics` changes in place, so it could not go back after a guess without a log.

## Measurements

One warm call on the real input, parsing included. Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average 8 to 10
(other work running), so **provisional**: reference and best in two rounds in turns, the naive version once. Most lines
of the reference were reported as `NOT STEADY`.

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 233 ms | refuses | 238 ms |
| **reference** | **40–41 ms** | **55–64 ms** | 42–48 / 64–86 ms |
| best | 5.6–6.9 ms | 9.0–9.2 ms | 9–11 / 11–13 ms |

The best version is about 6× faster. Parsing takes under 0.5 ms of either. A profile of the reference shows no single
hot spot: the largest entries are `Map.update!/3` (9 %), finding the neighbour (8 %) and `List.delete/2` (5 %).

The search on made-up boards, one call each, load average about 10; the heap is that of the process at the end:

| Board | Result | Time | Heap |
|---|---|---|---|
| two empty 7 × 7 rooms, 10 000 columns of wall between them | `:unsupported` | 0.2 s | under 1 MB |
| empty 100 × 100 | `:no_answer` (several circuits) | 0.2 s | 56 MB |
| empty 200 × 200 | `:no_answer` (several circuits) | 0.8 s | 241 MB |
| empty 500 × 500 | `:unsupported` | 1.7 s | 417 MB |

With a limit of 1 000 000 steps the last one took 5 s and 1.1 GB, and the rooms 0.4 s; hence 500 000.

## Rejected attempts

- **One integer per tile as the key** instead of `{row, column}`, in turns with the reference: 27–29 against 35 ms in
  part one, 39–40 against 50–53 ms in part two. Faster by a quarter, but the shared algorithm asks for plain tuples.
- **A check that a path does not close too early:** never needed, as the side that would close it is cut before.
- Not tried: bit masks instead of lists in the map, so it is not known how much of the gain of the best version comes
  from the bits and how much from the array; an undo log for `:atomics`; a check that the board is connected, which
  would answer the two rooms at once with `:no_answer`, but no other port has it.

## Tests

`make test FILTER=day09`: the examples, which need no guess (a limit of 0 steps tells); `\r\n` and empty lines around;
boards without traces; malformed boards; contradictions; empty boards with one circuit, several and none; two separate
circuits; the colour check; a search beyond the limit, with walls of several widths; a deep search; the accepted
answers. Seeded random boards:

- 150 boards of up to 6 × 6 drawn from a known circuit (the outline of a random tree of 2 × 2 blocks), 40 to 100 %
  damaged: all versions agree, and an answer is the print time of that circuit, which the test computes itself;
- 600 such boards of up to 12 × 12, part two only against that print time; most need guesses, but only a few of those
  have a single circuit;
- 3 000 small boards of random tiles, most of them without a circuit, on which all versions agree.

Checked by breaking the code: stopping at the first circuit, trying a guess only one way, and allowing small circuits
each fail the random tests and several others. Without the colour check only its own test fails.
