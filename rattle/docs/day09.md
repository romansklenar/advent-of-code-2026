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

- An unknown tile, ragged rows or an empty board: `Error::Input`.
- Given traces that contradict each other, or that point off the board or into an obstruction:
  `Error::Input`.
- Part two with no traces at all, or with no single loop: `Error::NoAnswer`. Given traces that
  already close a loop smaller than the board are rejected while reading: `Error::Input`.
- More than one loop solution, or a total beyond `i64`: `Error::Unsupported`.

## The Rattle solution

The state holds one value per edge between neighbouring cells: unknown, on or off. Border and
obstruction edges are off, and a known trace fixes its four edges. A worklist then applies the cell
rule: if two edges are on, the rest are off; if exactly two edges are still possible, both are on.
A cell with two edges on has a known shape.

- **Part one** is that fixpoint. It matches all three examples.
- **Part two** adds the loop rule.
  - Each cell at the end of a path of on-edges stores the cell at the other end, so adding an edge
    merges two paths in O(1).
  - The edge between the two ends of one path would close a loop too early. It is set off unless it
    closes the loop through every trace.
  - On the real input these two rules decide every edge, so no search is needed.
  - A depth-first search over board copies remains as a fallback. It branches on an edge at a path
    end, and it keeps going after the first solution to make sure the loop is unique.

Propagation is linear in the number of cells; the fallback search is exponential in the worst case,
but the real input never reaches it. Both parts run in under 10 ms with `rustc -O` (the whole process).

## Rattle notes

- The search clones the board for each branch (`#[derive(Clone)]` on a struct of `Vec`s). It uses
  an explicit stack, not recursion. `set` calls itself at most once, for the loop rule's off edge.
- The code uses `iter().flatten()` over `[Option<usize>; 4]`, a closure that captures `&self`,
  match guards on constants (`UP if r > 0`) and `Option::and_then` chains for the checked print
  time.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 11 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM
  (n2-standard-32); provisional, not a benchmark.
