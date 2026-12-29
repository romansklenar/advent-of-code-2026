# Day 9: Peaceful Parlor (Python)

Solution: [`aoc/day09.py`](../aoc/day09.py), best [`aoc/day09_best.py`](../aoc/day09_best.py) · tests:
[`tests/test_day09.py`](../tests/test_day09.py) · other languages: [Rust](../../rust/docs/day09.md),
[Go](../../go/docs/day09.md), [Swift](../../swift/docs/day09.md), [Kotlin](../../kotlin/docs/day09.md),
[Elixir](../../elixir/docs/day09.md), [Elm](../../elm/docs/day09.md), [Ruby](../../ruby/docs/day09.md),
[Rattle](../../rattle/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A board of obstructions and traces. A trace connects to exactly two of its four neighbours, which must connect back;
nothing connects to an obstruction or over the edge. Many traces are damaged: their shape is unknown. Each shape has a
print time, multiplied by `1 + row + 1000 · column` (from 0).

- **Part one:** deduce the shapes that follow from the neighbours, step by step; add up the traces with a known shape.
- **Part two:** repair the board so that all traces form one closed circuit; add up all of them.

Errors:

- traces that contradict each other: `NoAnswer` in both parts;
- no single circuit, or more than one: `NoAnswer` in part two;
- no traces, also an empty input: 0 in part one, `NoAnswer` in part two;
- a search of more than 2²¹ steps: `Unsupported`;
- rows of different lengths, an empty line inside the board, an unknown tile, a space: `Malformed`, also when the board
  contradicts itself. Empty lines around the board and `\r\n` are accepted, but not a lone `\r` at the end (Go and Kotlin take it).

## Solution

- **Naive, part one:** a list of possible shapes for each tile. Sweeps over the whole board cross out those that fit no
  shape of a neighbour, until nothing changes.
- **Naive, part two:** draws the board tile by tile in every way that fits the tiles above and to the left, all drawings
  side by side, then follows each finished one to see whether it is a single circuit. It has no loop rule and no
  guesses. It refuses boards of more than 6 × 6 tiles, so also the real input.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). It decides sides, not shapes: a
  side is joined, ruled out, or open. A trace with two sides joined has no others; one with only two possible sides has
  both joined. A stack holds the traces to look at again.
  - *Part two* (`Circuit`) adds the loop rule: the two ends of a path know each other, and must not be joined until the
    path holds every trace. On the real input nothing more is needed.
  - *Search:* where nothing follows, join the first open side and see what follows; after a contradiction or a circuit,
    take it back and rule the side out. It stops at the second circuit.
- **Best:** the same rules on the whole board at once. A map is one integer with a bit for each tile, so a round of the
  rules is a few dozen `&`, `|` and shifts. Part two keeps the ends of the paths in a dictionary and turns between
  these rounds and the loop rule. If a side stays open, or after 200 rounds, it calls the reference.

The reference deduces in linear time; the search is exponential in the worst case. Two things bound it:

- **Chessboard colours.** Every step of a circuit changes the colour, so a board with more traces of one colour has no
  circuit. This is checked only when a side is still open.
- **A limit of steps, not of guesses.** A step is a decision taken back or a trace passed again while looking for an open
  side, so the limit bounds the work also where one guess decides a whole board. What is never taken back happens
  once. The search only looks at traces that were open before the first guess.

## What Python brought

- **Integers of any length are maps of the board.** Of the other languages only Ruby has them built in.
  `int(digits, 2)`, `bit_count()` and `str.translate` build and read them without a loop over the tiles.
- **A generator of circuits:** `repairs` yields each one, and `islice(…, 2)` stops the search at the second.
- **No recursion:** guesses are a list, since an open 100 × 100 board needs thousands of them one inside another.
- **`lazy from aoc.day09 import …`** (new in 3.15) lets the two modules import each other.
- **Integers are exact,** so nothing limits the sum; Kotlin refuses one beyond 64 bits (in theory: the board would be huge).

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 29.81 ms | 26.42 ms |
| one | best | 1.99 ms | 2.01 ms |
| two | **reference** | 39.48 ms | 35.13 ms |
| two | best | 8.72 ms | 7.99 ms |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `make bench DAYS=9`, one run. Python 3.15, JIT off, Apple M4 Pro,
load average 10 to 14 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 229 ms | refuses | 218 ms |
| **reference** | **17.0 ms** | **22.0 ms** | 18 / 23 ms |
| **best** | **1.01 ms** | **4.40 ms** | 1.3 / 4.6 ms |

In turns, four rounds (median of 30 calls each), load average 10: best was about 16× faster in part one (1.01–1.05
against 16.7–17.0 ms) and 5× in part two (4.4–4.6 against 21.7–22.2 ms).

Made-up boards, part two of the reference, one call each, load average 8 to 11:

| Board | Time | Result |
|---|---|---|
| two 7 × 7 rooms, 2 or 10 000 columns of wall between them | 1.1 / 1.2 s | `Unsupported` |
| the same, 10 001 columns | 3 ms | `NoAnswer` by the colours |
| open 1000 × 1000 | 1.8 s | `NoAnswer`, two circuits found |
| open 2 × 50 000 | 0.11–0.18 s | the only circuit |

## Rejected attempts

- **Best part two as a mixture:** the maps for the rules of part one, then the state copied into the reference's
  `Circuit`, which finished the job. 8.7–9.6 ms, about half as fast as the dictionary of ends, and longer.
- **Best without a limit of rounds:** a round costs a whole board, however little it decides. A chain of deductions
  along 100 000 columns took 4.7 s in part one (reference 0.2 s), and part two of the open 2 × 50 000 board 8 s. With
  the limit they take 0.3 s and 0.2 s.
- **Limiting the naive part two by the number of traces** (36): drawings multiply with the width, so an open 1 × 36 board
  took 80 s and a 6 × 6 one 1.2 s. Hence the limit on both sides.

## Tests

`make test FILTER=day09` (about 2 s): the examples; `\r\n` and empty lines; boards without traces; open boards with one
circuit, several and none; two separate circuits; contradictions; malformed boards; a long strip and a long chain; a deep search; the
colours; the limit, with a narrow and a wide wall; the accepted answers. Seeded random boards:

- 300 boards of up to 6 × 6 drawn from a known circuit (the outline of a random tree of 2 × 2 blocks) and damaged: all
  versions agree, and an answer is the print time of that circuit, which the test computes itself;
- 1 000 such boards of 8 × 8, without the naive version; some need guesses (a limit of 0 steps tells);
- 1 500 small boards of random tiles, many of them without a circuit, on which all versions agree.

Checked by breaking the code. Each of these made tests fail: not restoring the other ends, the number of joins or the
place after a guess; stopping at the first circuit; letting a third side be joined; joining the ends too early or never;
no colour check (only its own test); in the best version no check for small circuits or third sides, and not calling the
reference, in either part. Not emptying the stack after a wrong guess changes no result, only the work.
