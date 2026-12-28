# Day 9: Peaceful Parlor

Solution: [`src/bin/09.rs`](../src/bin/09.rs) · benchmark: [`benches/day09.rs`](../benches/day09.rs) ·
other languages: [Go](../../go/docs/day09.md), [Swift](../../swift/docs/day09.md),
[Kotlin](../../kotlin/docs/day09.md), [Python](../../python/docs/day09.md),
[Elixir](../../elixir/docs/day09.md), [Elm](../../elm/docs/day09.md),
[Ruby](../../ruby/docs/day09.md), [Rattle](../../rattle/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

The "from day 9 on" workflow: solve, pass the examples, verify independently and submit first;
optimisations, benchmark, review and this documentation came after both answers were accepted.
Our answers are in the gitignored `data/answers.txt`.

## Part 1

**Task:** a grid of tiles. A tile is an obstacle (`#`) or a connector that leads in exactly two of
the four directions: `|`, `-` and the corners `F`, `7`, `L`, `J`. Some shapes are known, the others
are damaged (`.`). Neighbouring connectors must fit together, and nothing leads off the grid or
into an obstacle. Deduce as many damaged tiles as possible and add up the "print time" of all known
tiles: the shape's cost (`|` 2, `-` 3, `F` 5, `7` 7, `L` 11, `J` 13) times `1 + row + 1000 · column`
(both from zero).

The three examples (`data/examples/09.txt`, `09-2.txt`, `09-3.txt`) give 290,521, 50,104 (a board
that is already complete) and 1,853,455.

### Naive twin: narrowing shape sets (`part_one_naive`, `deduce_naive`)

Each tile keeps the set of shapes still possible (a 6-bit mask). A shape survives only if, in each
direction, some shape of the neighbour agrees on whether the two connect; the border and obstacles
never connect. Sweep the whole grid until nothing changes (arc consistency), then count the tiles
with a single shape left. O(sweeps · tiles), with up to O(tiles) sweeps in the worst case.

### Reference: the "degree 2" rule on edges (`part_one`, `Board`)

A tile's shape set always has the form "pairs of non-forbidden directions that contain all forced
ones", so every narrowing step only decides one connection between two tiles. It is therefore
enough to track the *edges* between neighbouring tiles (unknown / on / off) with one rule per free
tile: two edges on → the unknown ones are off; on plus unknown exactly two → the unknown ones are
on; more than two on or fewer than two possible → contradiction. A tile's shape is known when two
of its edges are on. This is the same deduction as the naive twin; the tests compare both on 210
generated boards.

### Optimisations and why

| Step | Time `part_one` (benchmark) | Why it helped |
|---|---|---|
| naive: shape masks, repeated sweeps (`part_one_naive`) | 3.30 ms | starting point |
| edges + tile queue + flat grid with a border (`part_one`) | 356 µs (9.3×) | points 1–3 below |
| no wasted work in the queue (after `/simplify`) | 268 µs (13×) | points 4–5 below |

1. **A queue instead of sweeps:** a tile is revisited only when one of its edges changed.
2. **A border of obstacles** around a flat grid: every free tile has four edges, found by addition,
   without bounds checks, division or `Option`.
3. **Edges instead of shape masks:** one write updates both neighbouring tiles.
4. **No queue while loading the known shapes:** the initial pass checks every tile anyway.
5. **A finished tile does not go back into the queue** (`done` in `Board::set`). Points 4 and 5
   together cut about 25 % of the time in both parts and over 80 % of the memory (see DHAT).

### Contract

All four functions behave the same way: a **contradictory input** (e.g. `-` at the left border)
returns `None`; a **malformed input** (empty, rows of different lengths, an unknown character)
panics with a message. One function, `rows`, checks the input for both the naive and the reference
parser. This is the one day where malformed input panics instead of returning `None`, so `None`
means only "no solution".

The examples are covered by tests, as are an empty board where only the corners can be deduced,
contradictory and malformed boards, and the 210 generated boards (solved examples and 40 random
loops with 0–95 % of the shapes hidden).

## Part 2

**Task:** repair *all* damaged tiles so that the connectors form a single closed loop through every
free tile, then compute the print time of the whole board. This is a Hamiltonian cycle in a grid
with some tiles prescribed: NP-complete in general, but the puzzle expects the loop to be
deducible. Examples: 662,985, 50,104 and 2,663,193.

### Naive twin: propagation + search (`part_two_naive`, `Loop`, `solutions`)

The same edges and degree rule, plus a rule against smaller loops: the on edges form separate
paths, and each path end remembers its other end (`end`, O(1) per merge, no union-find). An edge
between the two ends of one path would close a smaller loop, so it is set off unless that loop
would cover every tile; closing a smaller loop is a contradiction. When propagation stops with
unknown edges left, the search branches on one (preferably at a path end), trying on and off on a
cloned state. `solutions(input, 2)` stops at the second loop, and `part_two_naive` answers only
when the loop is unique.

**On our input, propagation alone decides every edge and the search never starts:** the rule
against smaller loops decides this puzzle.

### Reference: `Board` with the single-loop rule (`part_two`)

The part-one `Board` with `end` switched on (`None` in part one); the edge between two path ends is
found from the difference of their indices. The fallback search branches on the first unknown edge
and, like the naive twin and the shared reference
([`../../docs/algorithms.md`](../../docs/algorithms.md)), counts up to two solutions: a board with
several loops (e.g. an empty 4 × 4 board, six loops) gives `None`. On the real input the search
never starts, so the uniqueness check costs nothing.

There is **no `best` module**: the reference is also the fastest version, so `part_one` /
`part_two` serve both benchmarks (`tests/answers.rs` lists the day under `best = reference:`).

### Optimisations and why

| Step | Time `part_two` (benchmark) | Why it helped |
|---|---|---|
| naive: `Vec<Vec<…>>`, `edge()` with division and `Option` (`part_two_naive`) | 915 µs | starting point |
| flat grid with a border, edges by addition (`part_two`) | 402 µs (2.3×) | less branching and no division in the most frequent operation |
| no wasted work in the queue (after `/simplify`, points 4–5 in part 1) | 313 µs (2.9×) | same as in part 1 |

The naive version also parses into the part-one shape masks first (`parse`); the reference reads
the characters directly.

### Verifying the result independently

`solutions(input, 2)` found exactly one loop on the real input. A Python script (`python3 -I`) read
the rendered loop (`Loop::render`), checked obstacles, prescribed shapes, that every connector fits
its neighbour and that the loop visits every free tile, and computed the same print time. Part one
was checked the same way by an independently written Python deduction.

Tests cover the examples (each with a unique loop), random loops built from 2 × 2 blocks merged
along a random spanning tree, agreement with the naive twin on the 210 generated boards (many of
which need the search), boards with several loops, and impossible boards (a connector off the board,
two separate loops, an odd number of tiles).

## Benchmark and profiling

`cargo bench --bench day09` (arm64 laptop, release, real input; in CI `data/examples/09-3.txt`).
Final values after code review and `/simplify`, measured one after another on a quiet machine:

| Function | Time |
|---|---|
| `part_one_naive` | 3.57 ms |
| `part_one` | 268 µs (13×) |
| `part_two_naive` | 795 µs |
| `part_two` | 313 µs (2.5×) |

The naive part one got slower than its first measurement (3.30 ms) through the contradiction check
added in code review; the naive part two got faster (915 → 795 µs) because edges next to obstacles
are set only once. The naive part two beats the naive part one because it has a queue from the
start. After the uniqueness check (2026-12-19) a `--quick` run under load (load average falling from
about 20) gave `part_two` 359 µs and `part_two_naive` 985 µs, within the load noise.

DHAT (`cargo solve 9 --dhat`):

| Part | Total allocated | Peak | Blocks |
|---|---|---|---|
| 1 (before `/simplify`) | 1.46 MB | 841 kB | 24 |
| 2 (before `/simplify`) | 1.62 MB | 1.00 MB | 25 |
| 1 | 230 kB | 226 kB | 10 |
| 2 | 391 kB | 387 kB | 11 |

Before `/simplify` the peak was mostly the queue, which the needless pushes while loading the
shapes grew twice; now it stays within its initial capacity.

### Rejected attempts

- **A FIFO queue instead of a stack:** `part_one` 423 µs instead of 356 µs (+19 %), `part_two`
  486 µs instead of 402 µs (+21 %). The stack handles the tile just affected while its data are in
  the cache, and keeps the queue short.
- **`Loop::propagate` via `cell_edges`** instead of a hand-unrolled loop: the naive part two about
  45 % slower (`Loop::new` 0.84 → 1.25 ms); the loop stays unrolled, with a comment.
- **`deduce_naive` with `checked_add_signed` and `grid.get`** instead of `isize` coordinates: shorter
  but 5 % slower (3.55 → 3.72 ms).

## Open questions

- **The search has no limit.** It never starts on the real input, but an unfavourable board keeps it busy, and every
  guess copies the whole state. Made-up boards, reference, stopped after 20 s (2026-12-28, Apple M4 Pro, load 5–8, four
  at a time, so rough): two empty 7 × 7 rooms with a wall of 2 columns between them 11 s, with 10 000 columns over 20 s;
  an empty 9 × 9 board over 20 s; an empty 100 × 100 board 0.4 s, but 1.2 GB. A remedy: a budget of copied cells, as in
  `go/day09/day09.go` (`searchBudget`), an explicit stack, and stronger rules (chessboard parity, as in Swift and
  Kotlin; regions cut off from the rest).
