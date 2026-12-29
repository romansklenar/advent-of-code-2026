# Day 9: Peaceful Parlor (Elm)

Solution: [`Day09.elm`](../src/Day09.elm), best version: [`Day09/Best.elm`](../src/Day09/Best.elm) · tests:
[`Day09Test.elm`](../tests/Day09Test.elm) · other languages: [Rust](../../rust/docs/day09.md),
[Go](../../go/docs/day09.md), [Swift](../../swift/docs/day09.md), [Kotlin](../../kotlin/docs/day09.md),
[Python](../../python/docs/day09.md), [Elixir](../../elixir/docs/day09.md), [Ruby](../../ruby/docs/day09.md),
[Rattle](../../rattle/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A board of obstructions and traces. A trace connects exactly two of its four neighbours, which must connect back;
nothing connects to an obstruction or beyond the edge. The shape of many traces is unknown. Each shape has a base print
time, multiplied by `1 + row + 1000 · column` (from 0).

- **Part one:** deduce the shapes that follow from the neighbours, step by step; sum the print time of every trace with
  a known shape.
- **Part two:** repair the board so that all traces form one closed circuit; sum the print time of all.

Errors, as in Swift and Kotlin:

- traces that contradict each other: `NoAnswer` in both parts;
- no single circuit, or more than one: `NoAnswer` in part two;
- a board without traces, also an empty input: 0 in part one, `NoAnswer` in part two;
- a search of more than 2²⁰ steps: `Unsupported`; so is a sum beyond 2⁵³ − 1 (not tested, takes megabytes);
- rows of different lengths, an empty line inside the board, an unknown tile, a space: `Malformed`. Empty lines around
  the board and `\r\n` are accepted.

## Solution

- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). It decides sides, not shapes: a
  side of a trace is joined, cut, or still open. With two sides joined the others are cut; with only two left that can
  be joined, both are. The list `toCheck` holds the traces to look at again. That is part one.
  - *Part two* adds a rule: both ends of a path of joined traces know each other, and the side between them is cut until
    the path holds every trace. On the real input this decides everything (tested with a limit of one step).
  - *Search:* where nothing follows, take the first open side and put two boards on the queue, one with the side joined
    and one with it cut. A second circuit means `NoAnswer`.
- **Naive, part one:** a list of possible shapes for each trace; sweeps over the whole board cross out those that fit no
  shape of a neighbour, until nothing changes. It refuses after two million looks at a trace.
- **Naive, part two:** walks from the first trace in every possible way and keeps the walks that come back after
  visiting every trace. It knows none of the rules above, but refuses more than 34 traces. The naive versions share
  the parser and the sum with the reference, so tests with fixed answers check those.
- **Best:** the same algorithm and the same steps on a flat `Array`, with the sides of a trace as bits of one number.

**What bounds the search.** Deduction is linear in the number of traces (times log n), the search exponential.

- A circuit changes the colour of a chessboard with every step, so a board with more traces of one colour is refused at
  once, as in Swift and Kotlin.
- The limit counts steps, not guesses as in Swift and Kotlin: a step looks at one trace of one board, or skips a
  finished one, in O(log n) time and memory. A guess that decides very many traces therefore uses up more of the limit.

## What Elm brought

- **A guess costs nothing to take back.** Two boards share all they have in common: no log, no copy, no recursion.
- **`Err NoAnswer` is the contradiction.** In the search it only ends one board.
- **`Dict` with tuple keys is the price.** The generic comparison `_Utils_cmp` alone has 36 % of the samples in a
  profile of part two, the garbage collector 12 %.
- **`Dict.size` walks the whole tree.** Called at every joint, it probably cost the first part two most of its time, ten times that of today.
- **`{ board | … }` copies a record in a generic loop** (`_Utils_update`). It had 26 % of the samples in the first
  best version. Writing out all the fields in the hot places made part one 1.7 times faster.

## Measurements

One warm call on the real input, parsing included, on the quiet VM of [`docs/benchmarks.md`](../../docs/benchmarks.md)
(Node 26.15.1, one version after another):

| Version | Part one | Part two | First call | After elm-optimize-level-2 |
|---|---|---|---|---|
| naive | 969 ms | refuses | 1.04 s | 796 ms |
| **reference** | **234 ms** | **311 ms** | 305 ms / 404 ms | 186 ms / 252 ms |
| **best** | **41.7 ms** | **65.8 ms** | 87.3 ms / 115 ms | 36.8 ms / 53.1 ms |

Made-up boards, one first call of part two each, on the VM:

| Board | Outcome | Reference | Best |
|---|---|---|---|
| two empty 7 × 7 rooms, 2 columns of wall between them | `Unsupported` | 1.93 s | 486 ms |
| empty 316 × 316 (100 kB) | `NoAnswer` | 2.68 s | 1.13 s |
| empty 1000 × 1000 (1 MB) | `Unsupported` | 10.43 s, 1.3 GB | 4.11 s, 1.4 GB |

In part one a board whose first row follows trace by trace from its right end needs a sweep for every second column: with
25 000 columns the naive version gives up, the reference does not.

## Rejected attempts

- **Deciding shapes** in the queue, each trace with a list of those still possible: the first solution. Part one took
  about as long, but it is not the shared algorithm.
- **A comparison of positions without `==`** in the loop rule: 4 % faster in a long search.
- **A limit of 2²¹ steps:** an empty board of 20 × 30 000 then took 2.0 GB, too close to the limit of the heap.

Not tried: a `Dict` with packed keys, and lookup tables over sets of shapes, which made Go's best version faster.

## Tests

`make test FILTER=day09`: the examples; empty boards with one circuit, several and none; two separate circuits;
contradictions; boards without traces; the format; a search of thousands of guesses; searches and sweeps with a low
limit; the accepted answers. Seeded random boards:

- 150 damaged circuits of 24 traces, on which all versions agree in part two;
- 400 damaged circuits of up to 160 traces, made from the outline of a random tree of 2 × 2 blocks. An answer must be
  the print time that the test computes itself; a few boards need a guess to find their one circuit;
- 1 500 small boards of random tiles for each part, most of them contradictory.

Checked by breaking the code: no rule against small circuits (reference, best), stopping at the first circuit, never
trying the cut side: fixed and random tests fail. Three joined sides needed a test of their own, which was added.
Without the colour check only its own test fails.
