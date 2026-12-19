# Day 6: Obscured Airfield (Rattle)

Solution: [`day06/src/main.rt`](../day06/src/main.rt) · other languages:
[Rust](../../rust/docs/day06.md), [Ruby](../../ruby/docs/day06.md), [Go](../../go/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line names a light and the lights it is wired to (`id-a,b,c`). Wires are undirected, and a
light may have no line of its own. Together the wires form a square n x n grid. Part one asks for
the ID of the light in the middle. Part two turns, flips and shifts the grid so that lights 1, 2 and
3 sit at three coordinates given in the puzzle text, then asks for the coordinates `x,y` of another
light named there. The anchors (`(id, (x, y))`) and the wanted ID are constants in the code. The core function takes
them as parameters, so the example can use its own.

Edge cases:

- Wires that do not form exactly a square grid of side 2 or more: `Error::Input`.
- An even side has no middle light: `Error::NoAnswer`.
- A missing light, or anchors that no placement meets: `Error::NoAnswer`.
- Two placements that put the wanted light in different places would be `Error::Unsupported`.

## The Rattle solution

The lights get indices through a `HashMap`, and the neighbour lists are sorted, deduplicated
vectors. A grid has exactly four lights with two wires, its corners.

- **Layout.** Breadth-first search from one corner A gives each light's distance
  `dA = row + col`. A second corner B, at distance n - 1 from A, sits at (0, n - 1), and its distance
  `dB = row + (n - 1 - col)` gives `col = (dA - dB + n - 1) / 2` and
  `row = (dA + dB - (n - 1)) / 2`.
- **Check.** Every light sits on its own cell (an `occupant: Vec<Option<usize>>` per position
  catches two lights on one), every wire has length one, and there are 2n(n - 1) wires in all.
  Together these mean the graph is exactly the grid.
- **Part one** reads the occupant of position (n/2, n/2).
- **Part two** tries the 8 signed permutations of the axes. Light 1 fixes the shift, and a
  placement is kept only if it also puts lights 2 and 3 where they belong.

Two BFS passes plus the checks take O(n²) time and memory, under 10 ms with `rustc -O`
(the whole process).

## Rattle notes

- The only collection features used are `HashMap`, `VecDeque`, `sort` with `dedup`, and `iter_mut`.
- No `abs_diff` or `try_from`: a small `gap` helper gives the distance between two indices.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 2 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM;
  provisional, not a benchmark.
