# Day 10: Icy Expanse (Go)

Solution: [`day10/day10.go`](../day10/day10.go) · tests and benchmarks:
[`day10/day10_test.go`](../day10/day10_test.go) · other languages:
[Rust](../../rust/docs/day10.md), [Ruby](../../ruby/docs/day10.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of regions separated by blank lines. Each region is a grid of walls (`#`),
floor (`.`), robots (`@`, standing on floor) and shelters (`S`). A move sends a robot one step up,
down, left or right; a move into a wall does nothing. Every robot has to end on a shelter.

- **Part one:** moves go to one robot at a time. Find the fewest moves per region.
- **Part two:** every move is broadcast to all robots of the region at once (each moves if it
  can). Find the fewest broadcasts after which all robots stand on shelters at the same moment.

The answer is the product of the region minima.

**The promise we rely on, and check.** In the example and in our input, the walls cut every region
into *compartments* (connected floor areas), each with exactly one robot and its shelter(s). So
robots never meet. Part one is then a sum of distances, and in part two the robots only interact
through the shared moves. A compartment with two robots would need collision rules that the
statement leaves open for broadcasts, so both parts reject it as malformed (`aoc.ErrInput`) rather
than guess. Other input policy: an unknown tile is `aoc.ErrInput`; no regions at all, or a robot
whose compartment has no shelter, or (part two) robots that can never all stand on shelters at
once is `aoc.ErrNoAnswer`; a region without robots needs 0 moves; cells beyond the grid edge or a
short row count as walls; a product beyond `int` is an error (`aoc.ErrOverflow`).

Our input: 5 regions with 4, 12, 5, 3 and 2 robots in compartments of 31, 17, 31, 127 and 1,151
tiles. No two compartments are identical.

## The Go solution

**Part one.**

- **Naive** (`PartOneNaive`): a grid BFS (with a `map` of distances) from every robot, once to check
  that it reaches no other robot and once to find the nearest shelter. The first shelter in BFS
  order is the nearest.
- **Optimised** (`PartOne`): `compartments` flood-fills from every robot once, numbering the cells
  of each compartment `0..n−1` in BFS order (the robot is 0). It records the distance of the first
  shelter, and for part two the transition table `next[cell][direction]`. One pass over the
  grid, slices instead of maps. Part one is the sum of the recorded distances. Same O(cells)
  complexity as the naive version, but no repeated BFS and no maps.

**Part two.** A state is the tuple of robot positions. One broadcast is a deterministic step of
every robot's compartment, so this is a shortest word that drives all the small automata into
their shelter sets at once.

- **Naive** (`PartTwoNaive`): a BFS over the tuples of grid indices, each state a string key in a
  `map`. Correct, but region 2 (twelve robots, 17¹² ≈ 6 · 10¹⁴ tuples) is far out of reach (see
  Measurements). It is the reference on the example and on random small regions. It refuses a
  region once it has seen more than 2²⁰ states (`naiveStates`, an error wrapping
  `aoc.ErrUnsupported`). Counted with a throwaway test: the example needs at most 64,290 states per
  region, the random tests 76,433; on our input region 1 has 751,815 reachable states and region 2
  passes 2²² within 2.8 s. So the naive version gives up on our input after about half a second
  (region 1 in full, then region 2 to the cap) instead of running for many minutes.
- **Optimised** (`PartTwo`, `broadcastMoves`): **A\*** over packed states, in three named pieces:
  `packLayout` (the bit fields), `heuristicTerms` (the sub-problem tables) and `search` (the A\*
  loop).
  - A state is one `uint64`: each robot's local cell number in its own bit field (5 bits for a
    31-tile compartment, `layout.pack`/`unpack`). The start is 0 for every robot. A move is a lookup in `next` per robot.
    States wider than 64 bits are refused with an error. Our regions need 20, 60, 25, 21 and
    22 bits.
  - **Heuristic:** the maximum of exact distances of sub-problems. For every robot alone, and
    for every pair of robots whose joint table has at most 4,096 entries (`pairLimit`), a backward
    BFS over the (pair of) compartments gives the exact number of broadcasts until they stand on
    shelters together (`pairDistances`, with each compartment's predecessor lists built once; −1
    means never, and such states are pruned). A sub-problem
    can never need more broadcasts than the whole, and one broadcast changes each sub-problem's
    distance by at most 1. So the heuristic is admissible and consistent: the first goal state
    taken from the queue is optimal, and A\* also terminates (with `ErrNoAnswer`) when no solution
    exists. For a single robot the heuristic is exact.
  - **Goal test:** a robot's own term is 0 exactly when it stands on a shelter, so h = 0 means
    every robot is home. An entry sits in bucket f = g + h, so after the stale-entry check the
    goal test is f = g; h is not computed again for the popped state. (Checked with a temporary
    assertion h = f − g on every pop over all tests before it was relied on.)
  - **Queue:** f = g + h is a small integer, so a bucket queue (a slice of stacks indexed by f)
    replaces a heap. Within a bucket it is LIFO, so deeper states go first.
  - **Costs:** states of at most 22 bits keep their best g in a plain `[]int32` indexed by the
    state (`denseBits`, ≤ 16 MB), wider ones in a `map[uint64]int32`.
  - Identical compartments (same numbering, transitions and shelters) behave identically, so
    `distinct` keeps one of each. It does nothing on our input but is cheap.

The ideas (A\*, pairwise lower bounds, dense array up to 22 bits) match what the Rust and Ruby
sessions ended with; we read their notes only after our naive version and a first A\* with all
pairs had passed the accepted answers. The details differ: we combine single-robot terms with
size-limited pairs, and identical compartments are merged.

### How the optimised part two got there (per region, ms)

Single warm runs per region, the mean of 5, load average 10–16, so **provisional**:

| Version | R1 (4 × 31) | R2 (12 × 17) | R3 (5 × 31) | R4 (3 × 127) | R5 (2 × 1,151) |
|---|---|---|---|---|---|
| naive BFS, string keys (before the 2²⁰ cap) | 128 | see below | 2,507 | 703 | 373 |
| A\*, single-robot terms only, `map` | 0.61 | 11.1 | 2.9 | 2.5 | 19.2 |
| A\*, all pairs, `map` (first version) | 0.23 | 1.08 | 0.30 | 1.20 | 31.1 |
| A\*, singles + pairs ≤ 4,096, `map` | 0.18 | 1.13 | 0.25 | 2.50 | 21.9 |
| **A\*, singles + pairs ≤ 4,096, array ≤ 22 bits** | **0.29** | **1.00** | **0.27** | **1.16** | **5.9** |

- With all pairs, region 5's only pair table has 1,151² = 1.3 million entries; building it by
  backward BFS costs more than the search it guides. A limit removes it. Sweeping the limit
  (2⁸, 2¹⁰, 2¹², 2¹⁵, 2¹⁷, 2²²): below 2¹⁰ region 2 falls back to 10 ms (its pairs have 289
  entries); 2¹⁵ also enables region 4's pairs (127² = 16,129), which made no difference that rose
  above the noise once the dense array was in (1.2 vs 1.4 ms). We kept 2¹².
- The dense array is what makes region 5 fast (21.9 → 5.9 ms): A\* touches many states there (over
  140,000 according to the Rust notes; we did not count), and the map's hashing dominated. Region 1 (20 bits) gets slightly slower, because
  it now allocates and zeroes a 4 MB array for a search that touches few states. Region 3 is 25
  bits and stays on the map.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench . -benchmem -count 3`. Load average 14 → 22
during the run (other agents, and our own naive measurement in the background), so these numbers
are **provisional**:

| Version | Time | Memory | Allocations |
|---|---|---|---|
| part one naive (BFS per robot, maps) | 0.77–0.91 ms | 690 kB | 719 |
| **part one optimised (one flood fill, slices)** | **0.20–0.21 ms** | 227 kB | 332 |
| **part two optimised (A\*)** | **11.9–14.1 ms** | 38 MB | 25,392 |
| part two naive (BFS, string keys) | > 15 min (region 2 alone) | | |
| *example:* part two naive | 15–19 ms | 11 MB | 271,910 |
| *example:* part two optimised | 0.65–1.0 ms | 4.7 MB | 2,945 |

The *example* rows are the same benchmarks run without the real input, as in CI (e.g. `AOC_DATA`
pointing to a directory that holds only `examples/`).

**After the clean-up** (`broadcastMoves` split into `packLayout`, `heuristicTerms` and `search`;
successors computed into their own slice instead of mutating and re-decoding; predecessor lists
built once per compartment instead of once per pair; the goal test f = g instead of a fresh
estimate). Alternating runs of the previous and the new build, `-count 2` three times, load 8.5–9.3:

| Version | Before | After |
|---|---|---|
| part two optimised | 8.31–8.49 ms, 38.3 MB, 25,392 allocs | **7.95–8.26 ms**, 37.9 MB, 13,672 allocs |
| part one optimised | 0.127 ms | 0.120–0.121 ms (unchanged code) |
| *example:* part two optimised | 0.30–0.34 ms, 2,945 allocs | 0.26–0.31 ms, 1,156 allocs |
| *example:* part two naive | | 8.7–9.0 ms, 271,909 allocs |

The halved allocation count is the predecessor lists (66 pairs in region 2 used to rebuild them).

Before the cap, the naive part two on region 2 alone was killed by `timeout 900` after 15 minutes (900 s wall
clock, 132 s user and 994 s system time: the string-keyed map had grown so large that the kernel
was busy managing memory). Rust's naive BFS with `Vec<u16>` keys needed 63.5 s; the other four
regions together take 3.7 s in our naive version.

For comparison (their docs): Rust part one 17.9 µs, part two 12.5 ms (A\*), naive BFS 63.5 s;
Ruby + YJIT part one 1.03 ms, part two 79.7 ms (71.7 ms `_fast`). Our part one is ten times slower
than Rust's. Probably the main reason (not measured separately) is that `compartments` also builds
the transition tables that only part two needs. Under the 1 ms rule we did not split it.

## Profiling

`make profile DAY=10` (all benchmarks together):

- **CPU:** `runtime.madvise` is the largest single entry (16 %), followed by `runtime.kevent` and
  the GC threads. This is the runtime handing the dense cost arrays (16 MB for region 5, 8 MB for
  region 4, 4 MB for region 1, fresh in every call) back to the OS. Of our code: `grid.step` (the
  naive versions' grid moves, 9 %), `broadcastMoves` with its `estimate` closure (20 %
  cumulative; profiled before it was split into `search` and `heuristic.estimate`), `compartments` (8 %) and `pairDistances` (4 %).
- **Heap** (`-sample_index alloc_space`): `newBestCosts`, i.e. the dense arrays, is 74 % of all
  allocated bytes. Reusing them between regions or calls (a pool, or `uint16` costs for half the
  size) is the obvious next step. We did not take it: it needs shared state or a cap on g, and
  the time is already in Rust's range.

## Tests

`go test ./day10 -v`:

- the example: the product, and each of the three regions separately (28/21, 36/16, 48/34), in
  all versions;
- one robot (both parts equal its distance), the nearest of several shelters, two identical
  compartments (part one 4, part two 2: they move as one), two robots that need opposite moves
  (part one 2, part two `ErrNoAnswer`), a region without robots (0), a grid without a wall border;
- `ErrNoAnswer`: empty input, no shelter, a shelter only in another compartment; `ErrInput`: an
  unknown tile, two robots in one compartment;
- `\r\n` and surrounding blank lines; a product over `int` (`aoc.ErrOverflow`);
- 300 random inputs (`rand.NewPCG(2026, 10)`): 1–3 regions of 1–4 compartments. Each is a random
  maze (DFS spanning tree plus a few extra openings, so cycles occur) with one robot and usually
  one or two shelters; a quarter repeat the previous compartment. Both parts must agree with the
  naive versions (a little over half of the regions are solvable in part two, the rest end in
  `ErrNoAnswer`);
- 60 random regions of nine 2 × 2-room compartments (`rand.NewPCG(2026, 11)`): most of them need
  more than 22 bits per state, so the `map` branch of the costs is compared with the naive BFS too.
  Both random tests also assert that the naive part two never refuses their inputs (it would
  abstain, and the comparison would check nothing);
- the accepted answers on the real input (skipped without it).

Breaking the optimised version on purpose (pair distances growing by 2 per step instead of 1)
turned every test red.

Benchmarks: `BenchmarkPartOne` and `BenchmarkPartTwo`, both versions each, on the real input (or the
example without it). The naive part two refuses the real input (`naiveStates`), so it abstains
there: `Bench` skips its sub-benchmark and leaves it out of the agreement check. On the example (CI)
both versions run and must agree. `make bench-check` for day 10 takes about 1.7 s with the cap.

**Integer range.** Distances and region results are small. Only the product of the region results
is large, and it is computed with `aoc.Mul` and an overflow check (`aoc.ErrOverflow`). On our input
both products are below 10¹¹, far below 9.2 · 10¹⁸.
