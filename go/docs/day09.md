# Day 9: Peaceful Parlor (Go)

Solution: [`day09/day09.go`](../day09/day09.go) · tests and benchmarks:
[`day09/day09_test.go`](../day09/day09_test.go) · other languages:
[Rust](../../rust/docs/day09.md), [Ruby](../../ruby/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A rectangular board of obstructions (`#`), damaged tiles (`.`) and trace tiles of six shapes
(`|`, `-`, `F`, `7`, `L`, `J`), each connecting in exactly two of the four directions. A connection
needs a trace on the other side that connects back; obstructions and the edge of the board accept
none. Every tile weighs `1 + row + 1000 · column` (from 0), and each shape has a print time
(2, 3, 5, 7, 11, 13). Part one: deduce the shape of every damaged tile that is forced by these
local rules alone and sum shape time × weight over all tiles with a known shape. Part two: all
traces must form **one** closed loop through every non-obstruction tile; complete the board and sum
over all tiles.

Input policy: a board whose given tiles contradict each other (e.g. `-` on the left edge) has no
answer (`aoc.ErrNoAnswer`) in both parts. Part two also returns `ErrNoAnswer` when there is no
single loop (no traces, two separate loops, an odd number of cells) and when there is more than
one completion: we look for up to two and only answer a unique one. An empty input has no answer
either, as on days 1–7 and 10. Malformed (`aoc.ErrInput`): rows of different lengths, an unknown
character. Blank lines around the board, whitespace around each row and `\r\n` are tolerated;
a blank line inside the board is malformed (a row of the wrong length), as is a space inside a
row.

## The Go solution

Each cell holds the set of shapes it may still be, a 6-bit mask (a known tile has one bit, `.` all
six, an obstruction 0). The edge rule for a cell and its neighbour in direction d: if no shape of
the neighbour points back, the cell drops its shapes pointing at d; if every shape of the
neighbour points back, the cell keeps only those pointing at d. Applied until nothing changes
(arc consistency), it reproduces all three part-one examples and the accepted answer, so "deduce"
means exactly this local rule.

Part two adds the loop. A direction that every remaining shape of a cell has is a forced
connection; forced connections form chains. **Short-loop rule:** when the two ends of a chain are
neighbours, the edge between them is removed, unless the chain already holds every trace (closing
it would make a loop that misses something). A chain that is already closed but too short is a
contradiction. Where propagation stalls, guess a shape for the cell with the fewest left (on a
copy) and recurse, counting completions up to two.

- **Naive** (`PartOneNaive`, `PartTwoNaive`): a `[][4]int32` neighbour table (−1 for the edge or
  an obstruction), sweeps over the whole board until a sweep changes nothing, and for part two a
  full walk of all chains after every propagation (the closing edges found are removed after the
  walk, then we propagate again). O(sweeps · cells) per round.
- **Optimised** (`PartOne`, `PartTwo`, the `solver` type):
  - a **work queue** (a stack) instead of sweeps: only the neighbours of a changed cell are looked
    at again;
  - a **frame of obstructions** around the board, so the neighbours are at fixed offsets
    (`±1`, `±width`) and need no bounds test;
  - a **branch-free edge rule**: `allow[d][n]` (4 × 64 bytes, filled in `init`) is the set of
    shapes a cell may keep when its neighbour in direction d has mask n, so pruning a cell is
    `m & allow[0][n0] & allow[1][n1] & allow[2][n2] & allow[3][n3]`;
  - for part two the chains are kept **incrementally**: when a connection becomes forced
    (`mustGo[mask]`, another 64-entry table), its two chains join; the outer ends of each chain
    store each other (`end`) and the chain length (`size`). Joining is O(1) and only the new pair
    of ends can close a short loop, so the short-loop rule costs one neighbour check per join.
  - Backtracking stays as a fallback (`search` clones the solver). **On the real input
    propagation alone fixes every one of the 19,016 traces and the search never starts**, as in
    the Rust solution; the random test boards make sure the fallback works (see Tests).

Complexity: part one O(cells · revisits), where a cell is revisited only when a neighbour
changed; part two the same plus O(1) per forced connection, unless the search starts (exponential
in the worst case: Hamiltonian cycles are NP-complete in general).

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input (140 × 140), `go test -bench . -benchmem`, load average
≈ 11–17 (other agents running, so **provisional**):

| Version | Part 1 | Part 2 | Memory (1 / 2) | Allocations (1 / 2) |
|---|---|---|---|---|
| naive: neighbour table, sweeps, chain walks | 2.7–4.0 ms | 8.3–11 ms | 365 kB / 520 kB | 10 / 42 |
| naive after the simplification pass (no `wall` slice) | 2.6–2.7 ms | 8.1 ms | 344 kB / 500 kB | 9 / 41 |
| queue + per-cell neighbour table | 1.3–1.4 ms | 1.8–2.3 ms | 468 kB / 652 kB | 13 / 16 |
| + frame of obstructions (offsets, no table) | 1.25–1.38 ms | 1.8–3.5 ms | 488 kB / 672 kB | 14 / 17 |
| + branch-free `allow` table | 0.65–0.70 ms | 1.27–1.40 ms | 488 kB / 672 kB | 14 / 17 |
| + `mustGo` table, no neighbour table built | 0.55–0.67 ms | 0.80–1.27 ms | 169 kB / 353 kB | 13 / 16 |
| **optimised (final):** simplified (no `wall` slice, one `printTime`, bit loop with `TrailingZeros8`) | **0.49–0.51 ms** | **0.70–0.73 ms** | 148 kB / 332 kB | 12 / 15 |
| rejected (ablation): part two without the short-loop rule | | 256 ms | 810 MB | 33,685 |

The simplification pass (load average ≈ 10–17, old and new run alternately) is within noise:
part one 487–498 µs before, 492–514 µs after; part two 679–693 µs before, 703–728 µs after
(≈ 3 %), with one allocation and 20 kB less per call (no `wall` slice). A first variant that read
the rows with `strings.Fields` (as days 3 and 4 do) had 6 fewer allocations but was ≈ 5 % slower
in part one and silently accepted blank lines inside the board, so parsing stays line by line.

- The frame alone changed nothing measurable: the bounds tests were predictable branches. The
  `allow` table halved part one: the profile had put half of the time on the two `if`s of the edge
  rule, which depend on the data and are mispredicted.
- The last step stopped building the 313 kB `[][4]int32` neighbour table for the optimised version
  (it now lives in `linkNeighbours`, used by the naive one only); memory fell by 320 kB.
- The short-loop rule is what makes propagation finish: without it (closed short loops are still
  rejected, so the answer stays right) the search clones the state thousands of times.
- An earlier naive part two removed one closing edge and then propagated from scratch (a walk's
  result is stale once masks change): 150 ms. Collecting all closing edges of one walk first and
  removing them together is still correct (removing shapes only lengthens chains; a closing edge
  of a shorter chain stays forbidden) and brought it to 8–11 ms.

For comparison (their docs): Rust 268 µs / 313 µs (edge states, a stack, a framed grid; quiet
machine), Ruby + YJIT 6.9 ms / 8.3 ms. Go is ≈ 2–4× behind Rust, measured under a load of 11–17;
both parts take about a millisecond or less, so we stopped there (repo rule: no micro-optimising
below about a millisecond).

## Profiling

`make profile DAY=09` (all four benchmarks together; profiled before the `/simplify` pass, so the
shares describe the earlier code):

- **CPU:** the naive `board.prune` dominates (≈ 37 %, called from the sweeps); the optimised
  `solver.run` with its branch-free `solver.prune` is ≈ 23 % plus `push`/`set` ≈ 11 %. Runtime
  (`runtime.kevent`, preemption) ≈ 15 %, garbage collection after the per-call allocations.
- **Heap** (`-sample_index alloc_space`): `newSolver` 67 % (the padded masks, queue, `queued`, and
  for part two `conn`, `end` and `size`: two `int32` per cell), `parse` 18 %, the naive
  `linkNeighbours` 12 %.

## Tests

`go test ./day09 -v`:

- the three examples, both parts, both versions; the examples with `\r\n` and blank lines;
- empty boards: 4 × 4 in part one (only the corners follow), 2 × 2 in part two (one loop), 4 × 4
  in part two (several loops: `ErrNoAnswer`), 3 × 3 (odd: `ErrNoAnswer`), only obstructions;
- two separate loops are not one (`ErrNoAnswer` in part two, both counted in part one);
- empty input (`""`, blank lines): `ErrNoAnswer` in both parts;
- contradictory boards (`ErrNoAnswer` in both parts) and malformed ones (`ErrInput`: rows of
  different lengths, a blank line or a space inside the board, unknown tiles);
- random loop boards: a random tree on a coarse grid of up to 4 × 4, walked around on the doubled
  grid, is a loop through every cell of its 2 × 2 blocks (other cells become obstructions). With
  nothing hidden the board must be its own unique answer (50 boards); with 30–95 % of the shapes
  hidden, naive and optimised must agree (400 boards), and whenever part two answers, the answer
  must be the cost of the loop the board was drawn from (an oracle independent of both versions'
  uniqueness logic). The test counts the boards where
  propagation alone stalls (122 of 400) and the ones with a unique loop (278), so the backtracking
  fallback is exercised; plus 300 boards of random tiles (mostly contradictory);
- the accepted answers on the real input (skipped without it).

Breaking the optimised version on purpose (before the `/simplify` pass): a missing direction in `prune` fails six tests.
Allowing any loop to close in `join` is not caught, nor is dropping the short-loop rule: each
check alone keeps the answers right (the short-loop rule removes the closing edge before it can be
joined; without it, the closure check rejects short loops and the search does the rest, 256 ms).
Breaking both fails five tests.

Integer range: the sum is an `int` (64-bit); the largest term is 13 × (1 + rows + 1000 ·
columns), so even a 1000 × 1000 board sums to about 10¹³, far below 2⁶³. Chain lengths are `int32` (boards
up to 2 · 10⁹ cells).
