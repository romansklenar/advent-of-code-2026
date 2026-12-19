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
statement leaves open for broadcasts, and a general assignment in part one that no port has
proved, so both parts refuse it as unsupported (`aoc.ErrUnsupported`, the shared decision of
2026-12-19; it was `aoc.ErrInput` before) rather than guess. Other input policy: an unknown tile is `aoc.ErrInput`; no regions at all, or a robot
whose compartment has no shelter, or (part two) robots that can never all stand on shelters at
once is `aoc.ErrNoAnswer`; a region without robots needs 0 moves; cells beyond the grid edge or a
short row count as walls; a product beyond `int` is an error (`aoc.ErrOverflow`).

Our input has a few regions, from two robots in large compartments to a dozen robots in small
ones.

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
  `map`. Correct, but the region with a dozen robots is far out of reach (see Measurements). It is
  the reference on the example and on random small regions. It refuses a region once it has seen
  more than 2²⁰ states (`naiveStates`, an error wrapping `aoc.ErrUnsupported`): the example and
  the random tests stay well below that, our input does not, so the naive version gives up on it
  after about half a second instead of running for many minutes.
- **Optimised** (`PartTwo`, `broadcastMoves`): **A\*** over packed states, in three named pieces:
  `packLayout` (the bit fields), `heuristicTerms` (the sub-problem tables) and `search` (the A\*
  loop).
  - A state is one `uint64`: each robot's local cell number in its own bit field (as many bits
    as its compartment needs, `layout.pack`/`unpack`). The start is 0 for every robot. A move is a
    lookup in `next` per robot. States wider than 64 bits are refused with an error. Packing the
    joint state into one integer is plain arithmetic, so the shared reference allows it.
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
  - **Costs:** the best g of every state reached so far in Go's built-in `map[uint64]int32`.

This is the reference of the same-algorithm benchmark (`../../docs/algorithms.md`): A\* with LIFO
buckets, the heuristic max(single robot, pair tables of size product ≤ 4,096), the default map.
The Rattle port does the same. Before 2026-12-19 Go had two extras: states of at most 22 bits kept
their costs in a dense `[]int32` indexed by the state (no bound from the puzzle, only from our
input), and identical compartments were merged (`distinct`, which did nothing on our input). Both
are gone for the shared benchmark.

Where the ideas came from: we read the Rust and Ruby notes only after our naive version and a first
A\* with all pairs had passed the accepted answers. The other ports differ: Rust's heuristic is the
farthest robot alone (no pair tables), and it keeps a dense array for small states; Ruby builds
pair tables up to 1,024 entries (4,096 under the shared reference).

### How the optimised part two got there

Single warm runs per region, load average 10–16, so **provisional**; the regions in order of their
part-two cost:

- Single-robot terms only, `map`: tens of milliseconds on the hardest region. Adding the pair
  tables made the regions with many robots several times faster (the Ruby notes count about 37×
  fewer expansions).
- With all pairs, the region with two large compartments got one pair table of over a million
  entries: building it by backward BFS cost more than the search it guides. A limit on the size
  product removes it. Sweeping the limit (2⁸ … 2²²): below 2¹⁰ the many-robot region falls back
  to about ten times slower; above 2¹² nothing rose above the noise. We kept 2¹².
- A dense cost array for states of at most 22 bits then made the large-compartment region almost
  four times faster than the map (the map's hashing dominated there). It was dropped for the shared
  reference (see above).

## Best variant

For the "best per language" benchmark (`../../docs/algorithms.md` covers only the reference):

- **Part one:** best = reference (`PartOne`); its code did not change for the shared reference.
- **Part two** (`PartTwoBest` in [`day10/best.go`](../day10/best.go)): the optimised part two from
  before 2026-12-19, restored as it was beside the reference: the same compartments, heuristic and
  A\*, plus the two extras the reference dropped: identical compartments searched as one
  (`bestDistinct`) and the costs of states of at most 22 bits in a dense `[]int32` indexed by the
  state (`bestCosts`, sized by our input rather than by the puzzle), wider states in the map. Same
  input contract as the reference (a shared compartment is `aoc.ErrUnsupported` in both, as the
  helpers are shared). The tests run it in every part-two check, with `TestAcceptedAnswers/part2-best`.

Go 1.27.5, Apple M4 Pro, real input, `-count 3`, load average 2.8–3.9 (other agents running), so
**provisional**: reference 22.2 ms, 19 MB, 14,799 allocs; **best 7.8–7.9 ms**, 38 MB, 13,672 allocs
(2.8× faster, twice the memory: the dense array). On the example a single run is slower than the
reference: allocating the dense array outweighs a search that small.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench . -benchmem`, under load from other agents,
so **provisional**:

| Version | Time | Memory | Allocations |
|---|---|---|---|
| part one naive (BFS per robot, maps) | 0.77–0.91 ms | 690 kB | 719 |
| **part one reference (one flood fill, slices)** | **0.12–0.21 ms** | 227 kB | 332 |
| part two with the dense array and `distinct` (until 2026-12-19) | 7.95–8.26 ms | 37.9 MB | 13,672 |
| **part two reference (A\*, built-in map)** | **22.0–22.6 ms** | 19.1 MB | 14,799 |
| part two naive (BFS, string keys) | > 15 min (one region alone) | | |
| *example:* part two naive | 8.7–19 ms | 11 MB | 271,909 |
| *example:* part two optimised | 0.26–1.0 ms | 4.7 MB | 1,156–2,945 |

The two part-two rows were measured together, old and new test binaries run alternately on 2026-12-19 (`-bench /optimised -count 3`, two rounds), load average 14 falling to 4 while other agents worked, so **provisional**: the dense array and `distinct` took 8.0–8.3 ms in the same runs. The built-in map is about 2.7× slower, as the dense array's measurement had predicted for the region with large compartments; memory halves because no 4–16 MB arrays are zeroed. Part one is unchanged (0.12–0.16 ms).

The *example* rows are the same benchmarks run without the real input, as in CI (e.g. `AOC_DATA`
pointing to a directory that holds only `examples/`).

An earlier clean-up (`broadcastMoves` split into `packLayout`, `heuristicTerms` and `search`;
successors into their own slice; predecessor lists built once per compartment instead of once per
pair; the goal test f = g) halved the allocations at the same speed.

Before the cap, the naive part two on the many-robot region alone was killed by `timeout 900`
after 15 minutes (the string-keyed map had grown so large that the kernel was busy managing
memory). Rust's naive BFS with `Vec<u16>` keys needed about a minute.

For comparison (their docs): Rust part one 17.9 µs, part two 12.5 ms (A\*), naive BFS 63.5 s;
Ruby + YJIT part one 1.03 ms, part two 79.7 ms (71.7 ms `_fast`). Our part one is ten times slower
than Rust's. Probably the main reason (not measured separately) is that `compartments` also builds
the transition tables that only part two needs. Under the 1 ms rule we did not split it. (Rust's
part one was a bitmask assignment then; the shared reference is the flood fill.)

## Profiling

`make profile DAY=10` (all benchmarks together, with the dense array, before the shared
reference): `runtime.madvise` was the largest single entry (16 %), the runtime handing the dense
cost arrays back to the OS, which were 74 % of all allocated bytes. Of our code: `grid.step` (the
naive versions' grid moves), the A\* loop with its `estimate`, `compartments` and
`pairDistances`. With the built-in map the search's own hashing takes their place.

## Tests

`go test ./day10 -v`:

- the example: the product, and each of the three regions separately (28/21, 36/16, 48/34), in
  all versions;
- one robot (both parts equal its distance), the nearest of several shelters, two identical
  compartments (part one 4, part two 2: they move as one), two robots that need opposite moves
  (part one 2, part two `ErrNoAnswer`), a region without robots (0), a grid without a wall border;
- `ErrNoAnswer`: empty input, no shelter, a shelter only in another compartment; `ErrInput`: an
  unknown tile; `ErrUnsupported`: two robots in one compartment (both parts, both versions);
- `\r\n` and surrounding blank lines; a product over `int` (`aoc.ErrOverflow`);
- 300 random inputs (`rand.NewPCG(2026, 10)`): 1–3 regions of 1–4 compartments. Each is a random
  maze (DFS spanning tree plus a few extra openings, so cycles occur) with one robot and usually
  one or two shelters; a quarter repeat the previous compartment. Both parts must agree with the
  naive versions (a little over half of the regions are solvable in part two, the rest end in
  `ErrNoAnswer`);
- 60 random regions of nine 2 × 2-room compartments (`rand.NewPCG(2026, 11)`): wide states and
  searches that exhaust the map without a solution, compared with the naive BFS too. Both random
  tests also assert that the naive part two never refuses their inputs (it would
  abstain, and the comparison would check nothing);
- the accepted answers on the real input (skipped without it).

Breaking the optimised version on purpose (pair distances growing by 2 per step instead of 1)
turned every test red.

Benchmarks: `BenchmarkPartOne` and `BenchmarkPartTwo`, both versions each, on the real input (or the
example without it). The naive part two refuses the real input (`naiveStates`), so it abstains
there: `Bench` skips its sub-benchmark and leaves it out of the agreement check. On the example (CI)
both versions run and must agree. `make bench-check` for day 10 takes about 1.7 s with the cap.

**Integer range.** Distances and region results are small. Only the product of the region results
is large, and it is computed with `aoc.Mul` and an overflow check (`aoc.ErrOverflow`).
