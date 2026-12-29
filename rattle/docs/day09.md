# Day 9: Peaceful Parlor (Rattle)

Solution: [`day09/src/main.rt`](../day09/src/main.rt) · other languages:
[Rust](../../rust/docs/day09.md), [Go](../../go/docs/day09.md), [Swift](../../swift/docs/day09.md),
[Kotlin](../../kotlin/docs/day09.md), [Python](../../python/docs/day09.md),
[Elixir](../../elixir/docs/day09.md), [Elm](../../elm/docs/day09.md),
[Ruby](../../ruby/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A grid holds obstructions (`#`), damaged traces (`.`) and traces of known shape (`| - F 7 L J`).
Every trace links exactly two of its four neighbours, and never the border or an obstruction. Each
shape has a base print time, which is multiplied by `1 + row + 1000 x column`.

- **Part one:** deduce the shapes that local reasoning forces, then sum the print times of all
  traces whose shape is known.
- **Part two:** complete every damaged trace so that all traces form one closed loop, then sum the
  print times of the whole board.

Edge cases:

- An unknown tile or ragged rows: `Error::Input`.
- Given traces that contradict each other, or that point off the board or into an obstruction:
  `Error::Input`. So is a board that the cell rule alone refutes (a trace that cannot link two
  neighbours, such as the end of a single row), in part two as in part one.
- An empty board, or one with obstructions only: part one is 0 (a sum over nothing), part two
  `Error::NoAnswer`.
- Part two with no single loop: `Error::NoAnswer` (for example two rooms that each force their own
  small loop). Given traces that already close a loop smaller than the board are rejected while
  reading: `Error::Input`.
- More than one loop solution: `Error::Unsupported`. The print time is bounded by the board size,
  so it is not checked for overflow.

## The Rattle solution

The reference algorithm of [`docs/algorithms.md`](../../docs/algorithms.md): one state per edge
between neighbouring cells (unknown, on, off), on a grid framed by a ring of obstructions so that
no edge needs a border check. A worklist applies the cell rule: two edges on means the rest are off;
exactly two edges still possible means both are on. A cell with two edges on has a known shape.

- **Part one** is that fixpoint. It matches all three examples.
- **Part two** adds the loop rule: each end of a path of on-edges knows the other end, so joining
  two paths is O(1), and the edge between the two ends of one path is switched off unless it closes
  the loop through every trace. On the real input the two rules decide every edge. A depth-first
  search over board copies remains as a fallback; it keeps going after the first solution to make
  sure the loop is unique. Only when part two's propagation fails does it rerun part one's cell
  rule, to tell a malformed board (`Error::Input`) from one without a single loop
  (`Error::NoAnswer`).

Propagation is linear in the number of cells; the fallback search is exponential in the worst case,
but the real input never reaches it.

**Known limit: the search is not bounded.** An unfavourable board keeps it busy, and every guess copies the board. Made-up
boards, compiled with plain `rustc -O`, stopped after 20 s (2026-12-28, Apple M4 Pro, load 5–8, four at a time, so
rough): two empty 7 × 7 rooms with a wall of 2 columns between them 16 s, with 10 000 columns over 20 s; an empty 9 × 9
board over 20 s; an empty 100 × 100 board 0.2 s, but 0.7 GB. The verdict is about safety (no undefined
behaviour), not about time. A remedy: a budget of copied cells, as in `go/day09/day09.go` (`searchBudget`), and the chessboard check of
Swift and Kotlin.

**Best variant:** best = reference, no `best.rt`. Rejected: border checks and three reading passes
instead of the frame (slower and longer). Run times: [`docs/benchmarks.md`](../../docs/benchmarks.md).

## Rattle notes

- The search clones the board for each branch (`#[derive(Clone)]` on a struct of `Vec`s) and uses
  an explicit stack, not recursion. The edge setter calls itself at most once, for the loop rule's
  off edge.
- The dialect accepted `[usize; 4]` arrays iterated by reference, `iter().filter(..).count()` with
  a closure that captures `&self`, `Iterator::find` over a constant array, and `collect` into a
  `Vec<bool>`; a constant holding tuples needs `const_eval = True` in `BUILD.bazel`.
- The proved build (`scripts/check.sh`, compiler `3237c14`, `o3 = True`) gives a verdict with no
  contract and no proof by hand; the tests pass under `rattle_test` and both answers match
  `data/answers.txt`.
