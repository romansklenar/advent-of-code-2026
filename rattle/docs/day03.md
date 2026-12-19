# Day 3: Foggy Forest (Rattle)

Solution: [`day03/src/main.rt`](../day03/src/main.rt) · other languages:
[Rust](../../rust/docs/day03.md), [Ruby](../../ruby/docs/day03.md), [Go](../../go/docs/day03.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a rectangular map of trees (`#`) and ground (`.`). Count the squares whose four corners
are all trees: in part one only squares with sides along the grid, in part two squares at any
rotation (corners still on grid points). Each square counts once, whatever corner you start from.
An unknown character or rows of different widths are malformed input (`Error::Input`); a map with
no rows has no map to measure and no answer (`Error::NoAnswer`).

## The Rattle solution

A square is fixed by one directed edge `v = (dx, dy)` from corner `p` plus the turn: the other
corners are `p + (-dy, dx)` and `p + (dx - dy, dx + dy)`. Walking a square's edges in that turning
direction gives the four rotations of `v`, and exactly one of them has `dx > 0, dy >= 0`. So the
solution tries every ordered pair of trees `(p, p + v)` with `v` in that quadrant, checks the other
two corners in a `Vec<bool>` grid (bounds-checked, since corners can fall off the map), and counts
each square exactly once without dividing. Part one is the same loop restricted to `dy == 0`.
The count is below t² for t trees, so it needs no overflow check, and `Error::Unsupported` is never
built.
O(t²) for t trees; the whole process (both parts) takes under 10 ms on the real map with
`rustc -O`.

## Rattle notes

- `i64` coordinates (rotated corners go negative), a `Vec<bool>` indexed by `(y * width + x) as
  usize`, `bytes`, `lines`, `trim`; a small `struct` with one method.
- The tests write the 7 × 7 full map out as a literal rather than use `str::repeat`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 10 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM;
  provisional, not a benchmark.
