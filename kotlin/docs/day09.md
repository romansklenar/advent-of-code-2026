# Day 9: Peaceful Parlor (Kotlin)

Solution: [`Day09.kt`](../src/commonMain/kotlin/aoc/day09/Day09.kt) · tests:
[`Day09Test.kt`](../src/commonTest/kotlin/aoc/day09/Day09Test.kt) · other languages:
[Rust](../../rust/docs/day09.md), [Go](../../go/docs/day09.md), [Swift](../../swift/docs/day09.md),
[Python](../../python/docs/day09.md), [Elixir](../../elixir/docs/day09.md),
[Elm](../../elm/docs/day09.md), [Ruby](../../ruby/docs/day09.md),
[Rattle](../../rattle/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A board of obstructions and traces. A trace connects exactly two of its four neighbours, which must connect back;
nothing connects to an obstruction or beyond the edge. Many traces are damaged: their shape is unknown. Each shape has
a base print time, multiplied by `1 + row + 1000 · column` (from 0).

- **Part one:** deduce the shapes that follow from the neighbours, step by step; sum the print time of every trace
  with a known shape.
- **Part two:** repair the whole board so that all traces form one closed circuit; sum the print time of all.

Errors:

- traces that contradict each other: no answer, in both parts;
- no single circuit, or more than one: no answer in part two;
- a board without traces, also an empty input: 0 in part one, no answer in part two;
- a search that takes more than 2²⁰ guesses: unsupported; so is a sum beyond `Long`, but that takes a board of tens
  of megabytes, so no test covers it;
- rows of different lengths, an empty line inside the board, an unknown tile, a space: malformed. Empty lines around
  the board and `\r\n` are accepted.

## Solution

- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md); the first solution, written
  before reading it, already had this design. It decides sides, not shapes: each side of a trace is joined to the
  neighbour, not joined, or open. With two sides joined the others are not; with only two left that can be joined, both
  are. A stack holds the traces to look at again. That is part one.
  - *Part two* (`Circuit`, a subclass) adds one rule: the first and the last trace of a path know each other, and the
    side between them is ruled out until the path holds every trace. On the real input nothing more is needed.
  - *Search:* where nothing follows, join the first open side and see what follows. After a contradiction, or after
    the first circuit, take that back and rule the side out. A second circuit means no answer.
- **Naive, part one:** a list of possible shapes for each trace; sweeps over the whole board cross out those that fit
  no shape of a neighbour, until nothing changes.
- **Naive, part two:** draws the traces one after another in every way that fits the tiles above and to the left, all
  drawings side by side, and only then follows each finished one to see whether it is a single circuit. An empty
  6 × 6 board has up to 38 000 drawings at once, so it refuses anything larger. It shares with the reference the
  parser and the sum, which the tests check against fixed answers.
- **Best = reference:** both parts take a millisecond or less, and no variant below is 1.5× faster.

Deduction is linear in the number of tiles, the search exponential in the worst case. Two things bound it:

- **Chessboard colours.** Every step of a circuit changes the colour, so a board with more traces of one colour has no
  circuit. An empty 9 × 9 board is refused in 0.02 ms; without the check it runs into the limit of guesses.
- **The limit of guesses.** Two 7 × 7 rooms that pass the colour check only together have no circuit, and the search
  gives up after 0.3 s, as it does with two of 41 × 41. A guess looks only at the traces that were open before the first
  one, so the size of the wall between the rooms does not matter. The limit counts guesses, not time: guesses that
  decide very many traces each would still take long.

## What Kotlin and the JVM brought

- **No copies and no recursion.** Every decision goes into an `IntArray`; a guess remembers how many there were, and
  taking it back undoes the later ones in the opposite order. The other ends need no log: a trace in the middle of a
  path keeps its old value, which is right again once the path is cut there. An empty 100 × 100 board takes about
  9 600 guesses and 0.4 to 0.7 ms.
- **An `open class` with one hook** (`onDecision`) keeps the circuit rule out of part one.
- **`fold` and `flatMap` over whole drawings** make the naive part two a few lines, without backtracking.
- **`::partTwo` still fits `(String) -> Any`** although the function has a second parameter with a default value, the
  limit of guesses. Tests lower it: a limit of 0 tells whether a board needs a guess at all.
- **`ArrayDeque<Int>` boxes its numbers.** A plain `IntArray` as the stack was the largest gain (below).

## Measurements

One warm call on the real input, parsing included, `make bench DAYS=9`, three runs. Kotlin 2.5.0, JDK 25, Apple M4 Pro,
load average 5.4 to 6.1 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 30 ms | refuses | 87–119 ms |
| **reference** | **0.52–0.72 ms** | **0.85–1.05 ms** | 14–15 / 19–20 ms |

Variants, in turns with the reference (then still without the checked sum), three rounds, load average 5.8 to 6.5:

| Variant | Part one | Part two |
|---|---|---|
| **the reference itself** | **0.51–0.57 ms** | **0.85–0.92 ms** |
| `ArrayDeque<Int>` as the stack | 0.91–1.00 ms | 1.31–1.42 ms |
| `for (side in SIDES)` with a `val SIDES = UP..LEFT` | 0.75–0.84 ms | 0.91–1.02 ms |
| a trace goes on the stack again for every side drawn at the start | 0.67–0.72 ms | 0.81–1.07 ms |
| visiting only the open sides, bit by bit | 0.47–0.54 ms | 0.67–0.79 ms |

## Rejected attempts

- **`ArrayDeque<Int>`**, the first version, is 1.5 to 1.8× slower, probably through boxing (not profiled).
- **The range in a `val`** looks free, but is slower than a literal `UP..LEFT` (why was not examined).
- **Visiting only the open sides** with `countTrailingZeroBits` saves at most a fifth, and needs a loop that is harder
  to read, as a decision may close a side that the loop has not reached yet.
- Not tried: tables over sets of shapes, which made Go's best version faster than its reference.

## Tests

`make test FILTER=Day09Test`: the examples, which need no guess; `\r\n` and empty lines around; boards without traces;
empty boards with one circuit, several and none; two separate circuits; contradictions; malformed boards; boards that
need guesses, checked with a limit of 0; a deep search; a search beyond the limit; the accepted answers. Seeded random
boards:

- 1 000 boards of up to 6 × 6 drawn from a known circuit (the outline of a random tree of 2 × 2 blocks), 40 to 100 %
  damaged: the versions agree, and an answer is the print time of that circuit, which the test computes itself;
- 1 000 such boards of up to 12 × 12, only against the known print time; a few need guesses to find their one circuit;
- 3 000 small boards of random tiles, most of them without a circuit, on which the versions agree.

Checked by breaking the code. Each of these made random tests fail: not restoring the other ends or the number of
joined sides, letting a third side be joined, stopping at the first circuit, not ruling out a wrong guess, no check
for contradictions, no rule against small circuits. Without the colour check only its own test fails. Not emptying the
stack after a wrong guess fails none: that only keeps the stack within its size.
