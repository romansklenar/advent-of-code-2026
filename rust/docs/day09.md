# Day 9: Peaceful Parlor

Solution: [`src/bin/09.rs`](../src/bin/09.rs) · benchmark: [`benches/day09.rs`](../benches/day09.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

The "from day 9 on" workflow: first solve, pass the examples, verify independently and submit.
Optimisations, benchmark, review and this documentation came only after both answers were accepted.
Both stars were submitted and accepted on 2026-12-09 between 6:01 and 6:04.

## Part 1

**Task:** we have a grid of tiles. A tile is either an obstacle (`#`) or a path piece (a connector)
that leads in exactly two of the four directions: `|` up and down, `-` left and right, and the four
corners `F`, `7`, `L`, `J`. For some tiles we know the shape; the others are damaged (`.`). The
connectors must fit together: when a tile leads right, its right neighbour leads left, and vice versa.
Nothing leads out of the grid or into an obstacle. The goal is to deduce the shapes of as many damaged
tiles as possible and add up the "print time" of all known tiles. It is the product of the shape's
cost (`|` 2, `-` 3, `F` 5, `7` 7, `L` 11, `J` 13) and the positional weight
`1 + row + 1000 · column`, with rows and columns counted from zero.

The puzzle has three examples: 6 × 6 with the result 290,521, 3 × 3 already filled with the result
50,104, and 10 × 10 with the result 1,853,455. They are in `data/examples/09.txt`, `09-2.txt` and
`09-3.txt`.

Our input is a square board with obstacles, known shapes and damaged tiles.

### Algorithm 1: narrowing shape sets (`part_one_naive`, `deduce_naive`)

Each tile has a set of shapes that are still possible, stored as a 6-bit mask. A damaged tile starts
with all six shapes, a known one with one, an obstacle with none. For each tile and each direction we
ask whether the neighbour in that direction *can* lead back to us (yes/no). We keep only the shapes
whose answer to "I lead that way" is allowed by some of the neighbour's possibilities. The border and
obstacles answer only "no".

We sweep the whole grid over and over as long as something changes. The technical term for this is
*arc consistency* (AC). At the end we count the tiles that have a single shape left. This matches all
three examples, and on our input a few sweeps of the grid are enough.

The complexity is O(sweeps · tiles). In the worst case there can be up to O(tiles) sweeps, when
information "travels" across the whole grid one tile per sweep.

### Algorithm 2 (final): the "degree 2" rule on edges (`part_one`, `Board`)

Key observation: a tile's shape set always has the form "pairs of non-forbidden directions that
contain all forced ones". Every narrowing based on a neighbour only decides one connection between
two tiles: either it is connected, or it is not. So it is enough to work with *connections* (edges
between neighbouring tiles). Each is in the state unknown / connected / disconnected, and for every
free tile a single rule applies:

- if it already has 2 connected edges, the remaining unknown edges are disconnected;
- if connected and unknown edges together are exactly 2, the unknown ones are connected;
- more than 2 connected or fewer than 2 possible is a contradiction.

A tile's shape is known exactly when it has 2 connected edges. It is the same deduction as in
algorithm 1, just formulated differently. The tests compare both versions on 210 generated boards.

### Optimisations and why

| Step | Time `part_one` (benchmark) | Why it helped |
|---|---|---|
| naive: shape masks, repeated sweeps (`part_one_naive`) | 3.30 ms | starting point |
| edges + tile queue + flat grid with a border (`part_one`) | 356 µs (9.3×) | points 1–3 below |
| no wasted work in the queue (after `/simplify`) | 268 µs (13×) | points 4–5 below |

1. **A queue instead of sweeps.** In each sweep the naive version checks every tile, even though only a few of them change in the later sweeps. Now a tile gets into the queue
   only when one of its edges has changed. Each tile is thus processed only as many times as
   something changed around it.
2. **A border of obstacles.** The grid is stored as a single array of width `columns + 2` with a row
   and a column of obstacles all around. Thanks to that, every free tile has all 4 edges and no
   bounds checks are needed. The edges of tile `id` are `id - 1`, `id` (horizontal) and
   `size + id - width`, `size + id` (vertical), so addition is enough, without division or `Option`.
3. **Edges instead of shape masks.** One write to the edge array affects both neighbouring tiles at
   once. The question "what can the neighbour do" for each of the four directions goes away.
4. **No queue while loading the prescribed shapes.** Each known shape sets 4 edges, and each set pushes
   2 tiles into the queue: many entries which bring nothing new after the initial pass over all
   tiles, and the queue had to grow twice because of them. Now the queue is emptied after each prescribed shape, because
   the initial pass checks all tiles anyway.
5. **A finished tile does not go back into the queue.** When `propagate` fills in a tile's last
   unknown edges, that tile is decided. `set` gets its index (`done`) and does not push it into the
   queue, only the neighbour. Points 4 and 5 together cut about 25 % of the time in both parts and
   over 80 % of the memory (see DHAT).

### Rejected attempts

- **A FIFO queue instead of a stack (LIFO).** Tiles were processed in the order in which they
  arrived. It was slower: `part_one` 423 µs instead of 356 µs (+19 %), `part_two` 486 µs instead of
  402 µs (+21 %). The stack immediately processes the tile the change has just affected, so the
  deduction spreads "depth first" while the data are in the cache. FIFO also cannot shrink the queue,
  so it holds all pushes at once.

### Invalid and contradictory inputs

All four functions (`part_one`, `part_two` and both naive ones) behave the same way:

- a **contradictory input** (for example `-` at the left border) returns `None`. The naive deduction
  detects it by an empty shape set, the edge version by an attempt to connect an edge that is already
  disconnected;
- a **malformed input** (empty, rows of different lengths, an unknown character) fails with an error
  description (`panic!`). The check is done by a single function `rows`, called by both the naive
  `parse` and `Board::new`, so the rules cannot diverge.

### Tests

- `test_part_one`: all three examples from the puzzle;
- `test_part_one_counts_only_deduced_tiles`: an empty 4 × 4 board, where only the four corners can be
  deduced;
- `test_contradictory_boards`: contradictory boards return `None` in all four functions;
- `test_ragged_board_panics`, `test_empty_board_panics`, `test_unknown_tile_panics`: malformed input
  fails with a clear message;
- `test_part_one_matches_naive_on_generated_boards`: 210 boards, the naive and the fast version must
  agree. The boards are made from the solved examples and from 40 random loops (see part 2), with 0,
  30, 60, 80 or 95 % of the shapes hidden behind `.`.

### Result

On our input the print time is the accepted answer, kept in the gitignored `data/answers.txt` (accepted on
adventofcode.com on 2026-12-09). Independent verification: a Python script (`python3 -I`) with the
same deduction, but written differently (character sets, a queue), gave the same result on all three
examples and on the input.

## Part 2

**Task:** repair *all* damaged tiles so that all paths together form a single closed loop through all
free tiles. Then compute the print time of the whole board the same way as in part 1. In graph
terminology we are looking for a Hamiltonian cycle in a grid in which some tiles are prescribed.
Examples: 662,985 for the first board, 50,104 for the second (which is already a loop) and 2,663,193
for the third.

In general, finding a Hamiltonian cycle is NP-complete. The puzzle, however, expects the solution to
be deducible, and there are enough prescribed shapes.

### Algorithm 1: propagation + backtracking search (`part_two_naive`, `Loop`, `solutions`)

The same edges and the same "degree 2" rule as in part 1, plus a rule against smaller loops:

- The connected edges always form several separate paths. For each end of a path we remember its
  other end (array `end`). When edge `u–v` is connected, two paths merge into one and the new ends
  record each other. That is O(1), without union-find.
- When both ends of the same path are neighbours, the edge between them would close a smaller loop.
  It is therefore disconnected. The exception is when this would create a loop through absolutely all
  tiles.
- When connecting an edge closes a loop that does not contain all tiles, it is a contradiction.

When propagation ends and something remains unknown, an unknown edge is chosen (preferably at the end
of a path), "connected" is tried, and on a contradiction "disconnected". The state is cloned for each
branch. `solutions(input, 2)` looks for up to two solutions, so it can verify that the solution is
unique.

**On our input, propagation alone connects every edge of the loop and the search never
starts.** So this puzzle is decided by the rule against smaller loops.

### Algorithm 2 (final): `Board` with the single-loop rule (`part_two`)

It is the same structure as in the final version of part 1: a flat grid with a border, the edges of
neighbouring tiles computed by addition, and a stack as the queue. In addition the array `end` is
switched on (in part 1 it stays empty). The edge between two ends is found from the difference of the
indices: `1` means a horizontal edge, `width` a vertical one. Backtracking search stayed as a
fallback, only simpler: it takes the first unknown edge and returns the first solution found.

### Optimisations and why

| Step | Time `part_two` (benchmark) | Why it helped |
|---|---|---|
| naive: `Vec<Vec<…>>`, `edge()` with division and `Option` (`part_two_naive`) | 915 µs | starting point |
| flat grid with a border, edges by addition (`part_two`) | 402 µs (2.3×) | less branching and no division in the most frequent operation |
| no wasted work in the queue (after `/simplify`, points 4–5 in part 1) | 313 µs (2.9×) | same as in part 1 |

The naive version also first parses into the shape masks of part 1 (`parse`) and only then builds the
edges. The final version reads the characters directly. The rejected attempt with a FIFO queue is
described in part 1.

### Verifying the result independently

1. In Rust, `solutions(input, 2)` found **exactly one** solution on the real input.
2. A Python script (`python3 -I`) got the rendered loop (`Loop::render`) and verified:
   - the obstacles match;
   - the prescribed shapes stayed;
   - every connector fits its neighbour;
   - walking the loop from the first tile returns after visiting every free tile.

   It then independently computed the same print time.

### Tests

- `test_part_two`: the three examples from the puzzle;
- `test_part_two_examples_have_unique_loop`: the examples have a single solution;
- `test_random_loops_are_valid`: the random loop generator produces boards with a single solution.
  The loop is built from 2 × 2 blocks (each is a small loop) that are merged along a random spanning
  tree (DFS). Merging two neighbouring blocks toggles four edges (XOR of masks);
- `test_part_two_matches_naive_on_generated_boards`: 210 boards, as in part 1. 129 of them have a
  single solution (there the versions must agree exactly) and 83 need backtracking search, so the
  fallback branch is covered too. The two groups overlap (2 boards have a single solution that
  propagation alone does not find), so they do not add up to 210;
- `test_part_two_rejects_impossible_boards`: an edge leading off the board, two separate loops and a
  3 × 3 board (an odd number of tiles: a chessboard-coloured grid has no Hamiltonian cycle) return
  `None`.

### Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-09).

## Benchmark and profiling

`cargo bench --bench day09` (arm64 laptop, release, real input; in CI `data/examples/09-3.txt` is
used instead). Final values after code review and `/simplify`, measured sequentially on a quiet
machine:

| Function | Time |
|---|---|
| `part_one_naive` | 3.57 ms |
| `part_one` | 268 µs (13×) |
| `part_two_naive` | 795 µs |
| `part_two` | 313 µs (2.5×) |

The naive part one got slower compared with the first measurement (3.30 ms) because of the new
contradiction check (empty shape set) from the code review. The naive part two got faster
(915 → 795 µs), because the edges next to obstacles are now set only once, from the obstacle tile.

A curiosity: the naive part two is faster than the naive part one. It has a queue from the start,
whereas the naive part one sweeps the whole grid several times.

DHAT (`cargo solve 9 --dhat`):

| Part | Total allocated | Peak | Blocks |
|---|---|---|---|
| 1 (before `/simplify`) | 1.46 MB | 841 kB | 24 |
| 2 (before `/simplify`) | 1.62 MB | 1.00 MB | 25 |
| 1 | 230 kB | 226 kB | 10 |
| 2 | 391 kB | 387 kB | 11 |

Before `/simplify` the peak was mostly the queue: the needless pushes while loading the shapes grew
it twice. Now it fits into the capacity it gets at the start (one entry per tile). The rest is the
queue (8 bytes per tile), the edge array (2 bytes per tile), the `blocked` array and, in part 2,
`end` (8 bytes per tile).

## Unique loop only (2026-12-19)

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)) keeps this edge-state
design and lets the fallback search count up to two solutions. `Board::solve` now searches on after
the first complete board and returns it only when the loop is unique; `part_two_naive` uses
`solutions(input, 2)` the same way. A board with several loops (e.g. an empty 4 × 4 board, six
loops) gives `None` in both versions; before, each returned the first loop it found, and the two
could differ. On the real input the search never starts, so the work is unchanged: a `--quick` run after the
change (load average falling from about 20) gave `part_two` 359 µs and `part_two_naive` 985 µs,
within the load noise of the 313 / 795 µs below.

## Best variant: the reference (2026-12-19)

There is no separate `best` module: the reference keeps the optimised edge-state `Board`, and the
only change since the earlier version (commit `90e72ff`) is the uniqueness check above, which
costs nothing on the real input and fixes a contract gap (the earlier code could return a
different loop than the naive version). `part_one` / `part_two` therefore serve both benchmarks;
`tests/answers.rs` lists the day under `best = reference:`.

## Open questions

- Backtracking search does not start on the real input. If another input required a lot of guessing,
  cloning the whole state for each branch would be expensive. Stronger rules would help, for example
  a parity argument (chessboard colouring) or watching for regions cut off from the rest.

## Code review and simplification (2026-12-09)

The **code review** found these problems (fixed):

- **Contradictory input:** gave different results in the naive and the fast version. See "Invalid and
  contradictory inputs".
- **Rows of different lengths:** `Board::new` silently wrote them past the border.
- **Bottom border edges:** stayed "unknown", and backtracking search could in theory branch on them.
  Now all edges start as disconnected, and only edges between two free tiles are unknown.
- **Benchmark:** compared the part 2 versions regardless of how many solutions the input has. Now it
  compares unconditionally, because both inputs the benchmark uses (the real input and example 3) have
  a unique solution. The tests verify that.

**`/simplify`** (four angles: reuse, simplification, efficiency, the right level for fixes):

- a shared constant `DIRS` and functions `weight` (positional weight), `rows` (input check),
  `Loop::conn`, `Loop::ends` and `Loop::cell_edges`. `Loop::print_time` uses the table
  `COST_BY_CONN` instead of searching in `SHAPES`;
- `Board::set`, instead of `self.edges[e2] == UNKNOWN`, tests directly what matters: `e2 != e`
  (a two-tile path whose ends are joined by the edge just set). Part 1 is recognised by `end: None`
  instead of an empty vector;
- the random loop generator in the tests has one block merge instead of two copies;
- efficiency: points 4 and 5 in part 1. A third suggestion was also tried, reading the rows twice
  instead of storing the `fixed` array. The speed-up was small, but it simplified the code, so it
  stayed.

**Rejected while simplifying:**

- **`Loop::propagate` via `cell_edges`:** the `cell_edges` iterator instead of a hand-unrolled loop
  slowed the naive part two by about 45 % (`Loop::new` 0.84 → 1.25 ms, verified by alternating
  measurements and by reverting the changes one method at a time). The function stayed hand-unrolled
  and has a comment about it.
- **`deduce_naive` with `checked_add_signed` and `grid.get`** instead of `isize` coordinates and
  bounds checks: shorter code, but 5 % slower (3.72 → 3.55 ms when reverting). The original form
  stayed.
