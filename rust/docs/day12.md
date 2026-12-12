# Day 12: Unfathomable Workshop

Solution: [`src/bin/12.rs`](../src/bin/12.rs) · benchmark: [`benches/day12.rs`](../benches/day12.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

The last day of the event has only one puzzle. The second star goes to whoever has all the others,
and it is claimed with a button on the page, not with an answer (see "The second star" below;
obtained on 2026-12-12, 24/24). The answer was accepted on 2026-12-12 at 12:52. The scheduled run
started at 6:14 and was interrupted by a session outage (the scratchpad was deleted), so finishing
it had to wait for a manual "retry".

## Task

A schematic describes room types. Each has a one-character name and two shapes:

- **a recursive template:** a square grid of names of other rooms;
- **an ordinary (mundane) shape:** a square grid of walls and free tiles with one door in the
  middle of each side.

The map is made by expanding the template of room `T` recursively eight times (each name is
replaced by the whole template of that room) and finally replacing each name with its ordinary
shape. We look for the shortest path (steps up, down, left, right) from any free tile in the left
column to any free tile in the right column.

Example: 5 × 5 templates and 5 × 5 shapes. Without expansion the map is 25 × 25 with a path of 40
steps; after eight expansions the map is 9,765,625 × 9,765,625 with a path of 19,472,200 steps.

Our input has 36 rooms, 19 × 19 templates and 19 × 19 shapes, all doors in the middle of the sides.
The final map has a side of 19¹⁰ ≈ 6.1 · 10¹² tiles, so it cannot be built.

## Algorithm 1: build the map and BFS (`solve_naive`, `build`, `crossing_bfs`)

We build the map recursively and run BFS from all free tiles of the left column. This works only
for a small number of expansions: on our input the map after one expansion has 6,859 × 6,859 tiles
(47 million), and building it with BFS takes 142 ms. After eight expansions it is unusable, so
this day has no `part_one_naive`. The reference is `solve_naive(input, expansions)` for small
cases. BFS goes layer by layer and remembers only "visited" (`bool`), not the distance: on the map
after one expansion that is 47 MB instead of 376 MB.

## Algorithm 2 (final): summarising blocks level by level (`part_one`, `solve`, `compose`)

A **block** of level L is a room expanded to depth L: level 0 is the ordinary shape, level L is a
grid of blocks of level L − 1 following the template. From the outside, all we care about in a
block is:

- **ports:** tiles on the border through which the block can be crossed. A port from which no
  other port can be reached is dropped (`prune`);
- **distances between ports** inside the block.

That is `Summary`. The summary of level L is computed from the summaries of level L − 1
(`compose`):

1. the graph nodes are the ports of all 19 × 19 sub-blocks;
2. the edges are the distances inside the sub-blocks and a step of length 1 between opposite ports
   of neighbouring sub-blocks (the same position on the shared edge);
3. Dijkstra from each port on the outer border gives the distances between border ports, and that
   is the summary of the block.

The summary is computed for all 36 rooms at levels 0 to 9 (template `T` is level 1, and eight
expansions add eight levels). The answer is the smallest distance from a port on the left side to
a port on the right side of block `T` at level 9.

The computation is exact even when the shortest path leaves a sub-block and comes back into it:
the graph of level L contains all sub-blocks and all the connections between them.

### Why it is fast

On our input **every block has at most one live port on each side**, at all levels. The layout of
the ports is even the same at all levels as for the ordinary shape (0–4 ports per room). The graph
in `compose` therefore has only about 1,000 nodes. In total, roughly 1,400 runs of Dijkstra's
algorithm are made.

In general this need not be so. Tests with openings anywhere on the room border showed up to 494
ports per block after only two levels, and then computing all pairs is expensive. The puzzle,
however, gives each room only one door in the middle of each side, and pruning dead ports then keeps
their number small.

Complexity: O(levels · rooms · P · (n² · P) log) for P ports per block and an n × n template.

### Optimisations and why

| Step | `part_one` (benchmark) | Why |
|---|---|---|
| neighbours as `Vec<Vec<(node, weight)>>` | 12.5 ms | starting point |
| neighbours in a single array (CSR: `start[u]..start[u + 1]`) | 9.7 ms (−22 %) | two large allocations in each `compose` instead of ~1,000 small ones |
| symmetry: the last border port without its own Dijkstra, a flat `first` (after `/simplify`) | 7.7 ms (−39 %) | the graph is undirected, so `dist[a][b] = dist[b][a]`; with four border ports a quarter of the runs goes away |

Measurement showed that half of the time was spent building the graph and half in Dijkstra. Nodes
are created in the order in which they are processed, so the array of starts can be filled directly
while inserting the edges.

### Rejected attempts

- **Not taken over from `/simplify`:**
  - **building the graph topology once per room and only filling in the weights at each level:**
    an estimated 35–45 % of the time, but it needs a check that the port layout has not changed;
  - **computing only the rooms needed for `T`** (about 10 %);
  - **packing the distance and the node into a single `u64` in the heap** (5–10 %).

  At 7.7 ms this was not worth more complex code.
- **Stopping Dijkstra early,** as soon as all border ports are settled: no measurable effect
  (−0.6 %). The border ports are on opposite sides of the block, so Dijkstra goes through almost
  the whole graph anyway.

## Independent verification

1. **Brute force on the real input:** BFS on the built map gave 1,216 steps for 0 expansions and
   36,418 steps for 1 expansion, the same as the hierarchical computation.
2. **A Python prototype** (the same idea, independent code, ports as dictionaries) gave 40 and
   19,472,200 on the example and the same answer on the input.
3. **Example:** brute force and the hierarchy for 0, 1 and 2 expansions, the hierarchy also for
   eight.

## Tests

- `test_part_one`: the example from the puzzle (19,472,200);
- `test_small_expansions_match_brute_force`: the example for 0–2 expansions, brute force against
  the hierarchy (0 expansions = 40 from the puzzle);
- `test_random_schematics_match_brute_force`: 300 random schematics (2–5 rooms, 3 × 3 templates,
  5 × 5 shapes). Two thirds have doors only in the middle of the sides, as in the puzzle, and are
  tested for 0–2 expansions. One third has openings anywhere on the border (corner tiles are ports
  of both sides) and is tested for 0–1 expansions, because there the number of ports grows;
- `test_example_keeps_one_port_per_side`: on the example, every block at every level has at most
  one live port per side. It guards the assumption the speed of the method rests on;
- `test_no_crossing_is_none`: a map without a free tile returns `None`.

## Benchmark and profiling

`cargo bench --bench day12` (Apple Silicon, release, real input, the machine was busy):

| Function | Time |
|---|---|
| `day12_full/parse` | 0.16 ms |
| `day12_full/part_one` (8 expansions) | 7.7 ms |
| `day12/naive_one_expansion`, i.e. `solve_naive(_, 1)` (map 6,859²) | 142 ms |
| `day12/solve_one_expansion`, i.e. `solve(_, 1)` | 2.2 ms |

DHAT (`cargo solve 12 --dhat`, only the file `dhat-heap-12-part1.json`, because the last day has
no part two): 18.2 MB in total in 11,985 blocks (18,149 before `/simplify`), peak only 220 kB. The
summaries are small; the total volume comes from the repeated graphs in `compose`
(10 levels × 36 rooms).

## Changes to `tests/answers.rs`

The last day has no `part_two` function. The `days!` macro therefore has a second list
`part one only: day12 = "../src/bin/12.rs"`. Next to `solve` it also generates `parts(day)`, so the
test tells an unknown day ("not listed") from a missing part ("has no part 2"). This is checked
before the input is looked up, so that a typo does not count as "skipped".

## Code review and simplification (2026-12-12)

- **Code review:**
  - `\r\n` line endings and a check for one-character room names;
  - removed `part_one_naive`, which would have used up all memory on the real input;
  - less memory in the brute-force BFS;
  - more precise messages in `tests/answers.rs`.
- **`/simplify`:**
  - a shared function `neighbours`;
  - the block size is derived instead of stored in `Summary`;
  - the opposite side as `side ^ 2`;
  - `Schematic::start` as an array;
  - a check that all templates and grids are square and of the same size;
  - a comment on why an open corner tile has two ports;
  - distance symmetry in Dijkstra.

## The second star

When all the other stars are done, a button **[Deliver The Supplies]** appears under "Part Two".
It is a form with a fixed answer, not a puzzle. When the page text is copied (and in the Markdown
from aoc-cli), the button disappears and only "You have enough stars to ." is left. The scheduled
run therefore did not press it and left it to the user. The user pressed it on 2026-12-12:
**24 of 24 stars, the whole Advent of Code 2026 done.**

## Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-12).
