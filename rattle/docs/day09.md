# Day 9: Peaceful Parlor (Rattle)

Solution: [`day09/src/main.rt`](../day09/src/main.rt) · other languages:
[Rust](../../rust/docs/day09.md), [Ruby](../../ruby/docs/day09.md), [Go](../../go/docs/day09.md)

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

The board is framed by a ring of obstructions, so every trace has four neighbours and four edges,
and no edge needs a border check. The state holds one value per edge between neighbouring cells:
unknown, on or off. Reading the board takes two passes: the first copies the rows into the framed
grid, checks them and counts the traces (the loop rule needs that count); the second switches off
every edge towards an obstruction (the frame included) and fixes the four edges of each known
trace. A worklist then applies the cell rule: if two edges are on, the rest are off; if exactly two
edges are still possible, both are on. A cell with two edges on has a known shape.

- **Part one** is that fixpoint. It matches all three examples.
- **Part two** first runs part one's fixpoint, so that a board the cell rule refutes is
  `Error::Input` here too, and then adds the loop rule.
  - Each cell at the end of a path of on-edges stores the cell at the other end, so adding an edge
    merges two paths in O(1).
  - The edge between the two ends of one path would close a loop too early. It is switched off
    unless it closes the loop through every trace.
  - On the real input these two rules decide every edge, so no search is needed.
  - A depth-first search over board copies remains as a fallback. It branches on an edge at a path
    end, and it keeps going after the first solution to make sure the loop is unique. A
    contradiction found there only means that no single loop exists.

Propagation is linear in the number of cells; the fallback search is exponential in the worst case,
but the real input never reaches it.

| Version | Run time (`scripts/local.sh`, median of 3) |
|---|---|
| border checks, three reading passes | 31 ms |
| framed grid, part one's check before part two | 26 ms |

These are whole-process times on the real input from `scripts/local.sh`: the unproved Rattle build
in an x86-64 Docker container under Rosetta on an Apple M4 Pro, three runs each, load average about
4 (other sessions were working at the same time). A program that does almost nothing takes about
20 ms there.

## Rattle notes

- The search clones the board for each branch (`#[derive(Clone)]` on a struct of `Vec`s). It uses
  an explicit stack, not recursion. The edge setter calls itself at most once, for the loop rule's
  off edge.
- The code uses `[usize; 4]` arrays iterated by reference, `iter().filter(..).count()` with a
  closure that captures `&self`, `Iterator::find` over a constant array, and `collect` into a
  `Vec<bool>`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`), before the framed grid: the program got
  a verdict, so Rattle proved it safe (no undefined behaviour) with no contract and no proof by
  hand, and the binary that runs is the verdict's. Its tests passed under `rattle_test`, and both
  answers matched `data/answers.txt`. The current code has been built only without proofs
  (`scripts/local.sh`); the proofs have not been re-run.
- Run time on the real input, measured before the framed grid: 11 ms for the whole process, one
  run on a 32-vCPU x86-64 cloud VM; provisional, not a benchmark.
