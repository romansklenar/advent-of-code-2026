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
one completion: we look for up to two and only answer a unique one. An empty input sums to 0 in
part one (nothing to print: an empty sum, since 2026-12-19; it had no answer before) and has no
loop in part two. Malformed (`aoc.ErrInput`): rows of different lengths, an unknown
character. Blank lines around the board, whitespace around each row and `\r\n` are tolerated;
a blank line inside the board is malformed (a row of the wrong length), as is a space inside a
row.

## The Go solution

**Reference** (`PartOne`, `PartTwo`, the `edgeBoard` type): the edge-state design of the Rust,
Ruby and Rattle ports, the reference of the same-algorithm benchmark (`../../docs/algorithms.md`).

- The board is framed by a ring of obstructions, and every edge between two neighbouring cells has
  a state: unknown, on or off (`edge`, two per cell: to the right and down). Edges towards
  obstructions are off; the edges of a known trace are on (its two directions) or off (the others).
- **Degree-2 propagation** (a LIFO work queue of cells): a trace has exactly two edges on, so a cell
  with two edges on turns its unknown edges off, and a cell with only two edges left that are not
  off turns them on; more than two on, or fewer than two possible, is a contradiction. Changing an
  edge queues its two cells. This is the whole of "deduce" in part one: it reproduces all three
  examples and the accepted answer, and a cell's shape is known when both its edges on are known.
- **Part two** adds the loop rule (in the method `edgeBoard.set`): every path of on-edges knows its
  far end (`end`, kept at the two ends, `degree` per cell). An edge that would close a loop is
  allowed only if the loop holds every trace; when a new edge joins two paths and their far ends
  are neighbours, the edge between them is turned off unless closing it would complete the loop.
  Where propagation stalls, a **depth-first search** over copies of the board (an explicit stack)
  branches on one unknown edge, preferably at the end of a path with only two ways on (`choose`),
  off and on; it stops at the second loop, since only a unique one is an answer. On the real input
  propagation alone fixes every edge and the search never starts.
- **Naive** (`PartOneNaive`, `PartTwoNaive`): the first Go version reasons about **cells**: each
  cell holds the shapes it may still be as a 6-bit mask, the edge rule against each neighbour is
  applied by sweeping the whole board until nothing changes, and part two walks all chains of
  forced connections after every round to forbid short loops, guessing on copies where that
  stalls. Different representation, same deductions: an independent check of the reference.

**What changed for the shared reference (2026-12-19).** Go's optimised version was the mask design
made fast: a work queue over the masks, a frame of obstructions, branch-free lookup tables for the
edge rule (`allow[d][n]`) and the forced directions (`mustGo`), chains joined incrementally, and
the same backtracking fallback. It had the same complexity as the edge states; the change is the
representation, which three ports already used and which reads more directly than the mask tables.
Part one's empty input now gives 0. Kept from Go: an unknown character, ragged rows or a blank line
inside the board are malformed; contradictions and a non-unique loop have no answer.

Complexity: part one O(cells · revisits), where a cell is revisited only when one of its edges
changed; part two the same plus O(1) per edge turned on, unless the search starts (exponential in
the worst case: Hamiltonian cycles are NP-complete in general).

## Best variant

`PartOneBest` / `PartTwoBest` in [`day09/best.go`](../day09/best.go) are the port's fastest
solution, for the "best per language" benchmark: the mask design described above as it was before
the shared reference (padded grid, LIFO queue, the `allow` and `mustGo` tables as `bestAllow` and
`bestMustGo`, chains joined incrementally, guessing on copies where propagation stalls). It shares
the naive versions' `board`, `with`, `opposite` and `printTime`, and has its own parser
(`bestParse`) with the contract of that time: an empty input has no answer in part one too
(`aoc.ErrNoAnswer`, where the reference sums to 0); everything else is the same. Tests run it with
the other versions on the examples, edge cases and the random boards (it needs its search fallback
on as many of them as the reference), and check it against `data/answers.txt`; the benchmarks race
naive, reference (`optimised`) and `best`.

One trap when restoring it: `bestTables` builds the two tables with its own copy of `with`. Package
variables are initialised before any `init` function, and `best.go`'s `init` would also run before
`day09.go`'s (files go in name order), so tables built from the shared `with` came out empty and
both parts went wrong; the agreement checks caught it at once.

Measured on 2026-12-19 (`-count 3`, load average 3–8, so **provisional**): part one 0.50–0.51 ms
against the reference's 1.5–1.9 ms, part two 0.72–0.74 ms against 1.6 ms, about 3× and 2× faster
with 148 kB / 332 kB per call instead of 1.08 MB.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench . -benchmem`, load average ≈ 11–17 (other
agents running, so **provisional**). All rows but the last are the mask design, before the shared
reference:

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
| **reference: edge states, degree-2 propagation** | **1.44–1.47 ms** | **1.68–1.72 ms** | 1.08 MB / 1.08 MB | 13 / 13 |

Measured on 2026-12-19 at a load average of about 3.5 (the mask design took 0.49–0.63 ms / 0.69–0.84 ms in an alternating run just before, at a higher load). The edge states are about 3× slower and allocate more (an edge array of two bytes per cell, `end` as an `int` per cell, and a queue sized for every push it can ever receive, so it never grows; before that bound the growing queue had cost 2.8 MB per call). The mask version owed its speed to the branch-free tables; the shared reference values the plainer representation, and both parts stay below 2 ms.

The simplification pass (load average ≈ 10–17, old and new run alternately) is within noise:
part one 487–498 µs before, 492–514 µs after; part two 679–693 µs before, 703–728 µs after
(≈ 3 %), with one allocation and 20 kB less per call (no `wall` slice). A first variant that read
the rows with `strings.Fields` (as days 3 and 4 do) had 6 fewer allocations but was ≈ 5 % slower
in part one and silently accepted blank lines inside the board, so parsing stays line by line.

- The frame alone changed nothing measurable: the bounds tests were predictable branches. The
  `allow` table halved part one: the profile had put half of the time on the two `if`s of the edge
  rule, which depend on the data and are mispredicted.
- The last step stopped building the `[][4]int32` neighbour table for the optimised version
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

*This profile was taken of the mask version, which is now the best variant (`best.go`), not the reference.*

`make profile DAY=09` (all four benchmarks together; profiled with the mask design before the
`/simplify` pass, so the shares describe the earlier code):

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
- empty input (`""`, blank lines): 0 in part one, `ErrNoAnswer` in part two;
- contradictory boards (`ErrNoAnswer` in both parts) and malformed ones (`ErrInput`: rows of
  different lengths, a blank line or a space inside the board, unknown tiles);
- random loop boards: a random tree on a coarse grid of up to 4 × 4, walked around on the doubled
  grid, is a loop through every cell of its 2 × 2 blocks (other cells become obstructions). With
  nothing hidden the board must be its own unique answer (50 boards); with 30–95 % of the shapes
  hidden, the naive mask version and the edge-state reference must agree (400 boards), and whenever
  part two answers, the answer must be the cost of the loop the board was drawn from (an oracle
  independent of both versions' uniqueness logic). The test counts the boards where propagation
  alone leaves unknown edges (122 of 400) and the ones with a unique loop (278), so the depth-first
  search is exercised; plus 300 boards of random tiles (mostly contradictory);
- the accepted answers on the real input (skipped without it).

Breaking the mask version on purpose (before the `/simplify` pass): a missing direction in `prune`
failed six tests. Allowing any loop to close in `join` was not caught, nor was dropping the
short-loop rule: each check alone keeps the answers right (the short-loop rule removes the closing
edge before it can be joined; without it, the closure check rejects short loops and the search
does the rest, 256 ms). Breaking both failed five tests. The edge-state reference has the same two
checks.

Integer range: the sum is an `int` (64-bit); the largest term is 13 × (1 + rows + 1000 ·
columns), so even a 1000 × 1000 board sums to about 10¹³, far below 2⁶³.
