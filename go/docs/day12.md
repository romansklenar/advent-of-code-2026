# Day 12: Unfathomable Workshop (Go)

Solution: [`day12/day12.go`](../day12/day12.go) · tests and benchmarks:
[`day12/day12_test.go`](../day12/day12_test.go) · other languages:
[Rust](../../rust/docs/day12.md), [Ruby](../../ruby/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input lists room types. Each has a one-character name and two square grids of the same side
k: a **plan** (a grid of room names) and a **floor** (walls `#` and floor `.`, with one opening in
each of the four outer walls). The workshop starts as room `T`'s plan; one expansion replaces
every name with that room's plan. After eight expansions every name is drawn as its floor. The
answer is the fewest steps (up, down, left, right) from a floor cell in the leftmost column of
that map to one in the rightmost column. Day 12 is the last day and has only part one.

The example (k = 5) gives 40 steps without expansions (a 25 × 25 map) and 19,472,200 after eight
(a side of 5¹⁰). Our input has 36 rooms with k = 19, so the map has a side of 19¹⁰ ≈ 6.1 · 10¹²
cells and can never be built.

Input policy: a missing room `T`, a name used but not defined, grids that are not square or not
all of one side, an even side, a character other than `#`/`.` in a floor, or a wall without
exactly one opening in its middle are malformed (`aoc.ErrInput`). No way across is
`aoc.ErrNoAnswer`.

## The Go solution

**Blocks.** A block of level 0 is a room's floor; a block of level L is the room's plan filled with
level-(L − 1) blocks. The whole map is `T`'s block at level 9 (the plan is level 1, plus eight
expansions). From outside, a block is described by a `doors` value: the fewest steps between its
four **middle doorways** (north, east, south, west) inside it, `-1` when there is no path.

- Level 0: a BFS from each doorway over the floor (`roomDoors`).
- Level L (`combine`): a graph with a node per doorway of each of the k × k child blocks, the
  children's `doors` as edges inside each child and one step between facing doorways of
  neighbouring children. Dijkstra from the block's four middle doorways gives its `doors`.
- The answer is `T`'s block at level 9, west to east.

A path that leaves a child and comes back is covered: the parent's graph holds all children and
all links between them.

**The assumption, and its check.** Four doorways describe a block only if nothing can pass through
the other cells of its outer wall. Every child on the wall has its own middle doorways there, so a
block's outer wall has k^L openings, not four. `sideDoor` checks it for every block: a union-find
over the block's graph, then every component that holds two or more outer-wall doorways must not
hold one off the middle (otherwise a path could enter or leave there). A block that fails, or that
contains a failed child, is marked `bad` (`unusable`, shared by both versions), and if room `T` depends on one the answer is `errSideDoor` (wrapping `aoc.ErrUnsupported`,
documented as unsupported). On our input and the example every block that `T` depends on passes, at
every level (a failing block that `T` does not use is ignored): the off-middle doorways always
lead into closed-off pockets. This is the same observation as in the
Rust and Ruby notes (at most one live port per side), but there the code keeps a general list of
ports per block; we check the property and keep four fixed doorways instead, with a `[4][4]int`
per block and no port lists at all.

The tolerance: blank lines (one or more, also with spaces) between grids, `\r\n`, whitespace
around the input and around each line, and a plan written right below its header without a blank line.

**Versions.**

- **Brute force** (`bruteForce(input, n)`, the literal first version): build the map for n
  expansions (side k^(n+2)) and run a layer-by-layer BFS from every open cell of the left column;
  it marks visited cells in the map itself instead of keeping distances. It refuses maps over
  2²⁴ cells (`errTooLarge`), so it handles the example up to n = 3 and our input only at n = 0
  (361 × 361; n = 1 would be 6,859², 47 million cells). It is the oracle in the tests and races
  the others at n = 0 in `BenchmarkNoExpansion`.
- **Naive** (`PartOneNaive`): the block idea in its first form: every room at every level
  (10 levels × 36 rooms), a fresh scratch graph per block, a full Dijkstra from all four middle
  doorways.
- **Optimised** (`PartOne`): only the blocks `T` actually uses (computed top-down first), one
  scratch graph reused for all blocks, and Dijkstra only between middle doorways that the
  union-find of the side-door check already found connected. It runs from at most three of them
  (distances are symmetric) and stops as soon as the remaining targets are settled.

Complexity: levels × rooms × (k² union-find + up to 3 Dijkstras on 4k² nodes, O(k² log k)).

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `make bench DAY=12` (`-benchmem`), load average 13–15 (other
agents running, so provisional):

| Version | Time | Memory | Allocations |
|---|---|---|---|
| naive: every room, every level, full Dijkstra × 4 | 24.9 ms | 14.6 MB | 7,415 |
| **optimised:** only what `T` needs, connected pairs, symmetric, early stop | **12.1 ms** | 0.51 MB | 1,281 |
| brute force, no expansions (361 × 361 cells) | 0.40 ms | 0.33 MB | 756 |
| naive, no expansions | 3.3 ms | 2.0 MB | 1,933 |
| optimised, no expansions | 0.25 ms | 0.51 MB | 1,272 |

Re-measured after the clean-up (`unusable` shared by both versions, an index loop instead of
`queue = queue[1:]` in `roomDoors`, `aoc.Add` in Dijkstra), alternating with the previous build,
load 6–8, `-count 2` twice:

| Version | Before | After |
|---|---|---|
| naive | 20.3–20.7 ms, 7,414 allocs | 20.5–21.0 ms, 6,984 allocs |
| optimised | 10.35–10.47 ms, 1,281 allocs | 10.46–10.55 ms, 851 allocs |
| optimised, no expansions | 0.19–0.20 ms, 1,272 allocs | 0.18–0.19 ms, 842 allocs |

The times are within the noise (≈ 1 %); the queue that keeps its buffer saves 430 allocations per
run (the old `queue[1:]` lost its capacity and regrew).

For comparison (their docs): Rust 7.7 ms, Ruby + YJIT 158 ms optimised and 152 ms fast (sequential
re-measurement), Ruby naive 670 ms.

The first naive version counted the components in `sideDoor` with two maps per block; it took
28 ms and 18 ms optimised (load ≈ 25, 6,479 allocations per optimised run). Replacing the maps
with per-root counters in the scratch graph (both versions share `sideDoor`) brought the
optimised version to about 10.5 ms (1,288 allocations); the naive version profits too, so the
naive numbers above already include it. The rest of the 2× between the versions is fewer
Dijkstras, 409 instead of 1,296 per run (counted; only connected pairs, symmetry, only `T` at the
top), and the reused scratch graph (the naive version allocates 14.6 MB of graphs). A `[256]int`
instead of a `map[byte]int` for room names in the parser is kept because it reads just as well,
but it made no measurable difference (10.4 → 10.3 ms).

**Rejected attempts:**

- **`container/heap`** instead of the hand-written `nodeHeap` (about 40 lines): it boxes every
  pushed item in an `any`, one allocation per push. Optimised version 18.2–21.2 ms against
  10.5–10.6 ms for the hand-written heap (alternating runs, load 6–7), 483,252 allocations
  against 851. The hand-written heap stays.

- **A packed heap** (`distance << 11 | node` in one `int` instead of a two-field struct): 10.35 →
  10.03 ms (3 %), at the price of a node limit and an overflow guard on the shift. Not kept.
- **Not taken (estimated):** skipping the side-door union-find once the levels' connectivity
  stops changing (it is about 13 % of the profile), and building each room's graph once and only
  updating weights per level, as the Rust notes estimate. At 10–12 ms, neither is worth a second
  code path.
- **Early stopping** is in the optimised version, but it gains almost nothing: without it
  10.58 ms against 10.52 ms (0.6 %, load ≈ 10), as Rust found too. The targets sit on the far
  side of the block, so Dijkstra visits most of it anyway. It stays because it costs one line.

## Profiling

`make profile DAY=12` (CPU and heap profile of both benchmarks):

- **CPU:** of our code, Dijkstra (`dijkstra` with the heap's `pop` and `push`) is the largest
  part, then the brute force, `roomDoors` (4 BFSs per room, 144 per run), and `sideDoor` with `find`.
  A large share of the samples is the runtime (`kevent`, `madvise`, `pthread_cond_*`): the
  garbage collector, mostly for the naive version's per-block graphs.
- **Heap** (`-sample_index alloc_space`): `newBlockGraph` (naive: a fresh graph per block) and
  `roomDoors` (a distance array and a queue per room) lead, then the parser and the brute force's
  map. The optimised version allocates 0.5 MB per run, mostly parsing and `roomDoors`.

## Tests

`go test ./day12 -v`:

- the example with eight expansions (naive and optimised);
- the example at 0 expansions = 40 (from the puzzle text) for brute force, naive and optimised,
  and at 1–2 expansions all three must agree;
- the real input at 0 expansions: brute force against both hierarchical versions (no literal);
- a 1 × 1 workshop (one floor cell): 0 steps, also for the brute force at eight expansions;
- a walled-off centre: no answer;
- a straight corridor (Ts along the middle row of the plan, a closed room elsewhere):
  5^(n+2) − 1 steps, checked at n = 0, 2 and 8;
- `\r\n`, extra blank lines, surrounding and leading whitespace and a plan without a blank line after its
  header;
- malformed inputs (`aoc.ErrInput`): empty input, no room `T`, an undefined name, a room defined
  twice, a grid that is not square, grids of different sides, an even side, an unknown character,
  a wall without an opening, two openings, an opening off the middle, a bad header, a missing
  floor;
- a schematic whose doorways all connect, so blocks can be crossed through off-middle doorways:
  `errSideDoor` from both versions, while the brute force still walks it (8 steps at n = 0);
- the brute force refuses the example at eight expansions (`errTooLarge`);
- 200 random puzzle-like schematics (`rand.NewPCG(2026, 12)`; k = 3 or 5, 1–4 rooms plus a closed
  room on every off-middle border position of every plan, so the four-doorway property holds):
  brute force, naive and optimised agree at 0–2 expansions, naive and optimised at eight. The test
  asserts that both answers and no-answer cases occur (39 and 161 at eight expansions);
- `TestAcceptedAnswers`: the accepted answer on the real input (skipped without it).

Breaking the optimised version on purpose (one extra step in every block distance) turns eight
tests red.

**Integer range.** Distances are `int` (64-bit). On our input the answer and every block distance
stay below 10¹⁵, far from 2⁶³ ≈ 9.2 · 10¹⁸. The worst case grows by up to about k² per level, so
an adversarial input could overflow; Dijkstra checks every addition (`aoc.Add`) and returns
`aoc.ErrOverflow` instead of a wrong number. The "unreachable" value `-1` never enters an addition.
