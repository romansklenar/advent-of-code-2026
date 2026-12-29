# Day 12: Unfathomable Workshop (Go)

Solution: [`day12/day12.go`](../day12/day12.go) · tests and benchmarks:
[`day12/day12_test.go`](../day12/day12_test.go) · other languages: [Rust](../../rust/docs/day12.md),
[Swift](../../swift/docs/day12.md), [Kotlin](../../kotlin/docs/day12.md),
[Python](../../python/docs/day12.md), [Elixir](../../elixir/docs/day12.md),
[Elm](../../elm/docs/day12.md), [Ruby](../../ruby/docs/day12.md),
[Rattle](../../rattle/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input lists room types. Each has a one-character name and two square grids of the same side
k: a **plan** (a grid of room names) and a **floor** (walls `#` and floor `.`, with an opening in
the middle of each of the four outer walls). The workshop starts as room `T`'s plan; one expansion
replaces every name with that room's plan. After eight expansions every name is drawn as its floor. The
answer is the fewest steps (up, down, left, right) from a floor cell in the leftmost column of
that map to one in the rightmost column. Day 12 is the last day and has only part one.

The example (k = 5) gives 40 steps without expansions (a 25 × 25 map) and 19,472,200 after eight
(a side of 5¹⁰). Our input's map is far larger still and can never be built.

Input policy: a missing room `T`, a name used but not defined, grids that are not square or not
all of one side, an even side, or a character other than `#`/`.` in a floor are malformed
(`aoc.ErrInput`). No way across is `aoc.ErrNoAnswer`. A block (a floor included) that can be
entered or left through an opening off the middle of a side is outside the model
(`errSideDoor`, unsupported, see below); a walled middle doorway simply leads nowhere. Until
2026-12-19 Go required exactly one opening per outer wall, in its middle, as malformed input; the
shared contract (the Rattle port's) leaves that to the side-door check.

## The Go solution

**Blocks.** A block of level 0 is a single floor cell (its four doorways 0 apart) or a wall cell
(no way through); a room's floor is a block of level 1 made of those, and a block of level L + 1 is
the room's plan filled with level-L blocks. From outside, a block is described by a `doors` value:
the fewest steps between its four **middle doorways** (north, east, south, west) inside it, `-1`
when there is no path. The whole map is `T`'s block at the top level (the floor, the plan, plus
eight expansions).

Every level, the floors included, is measured the same way (`blockDoors`): a graph with a node per
doorway of each of the k × k child blocks, the children's `doors` as edges inside each child and
one step between facing doorways of neighbouring children; Dijkstra from three of the block's
middle doorways (distances are symmetric) gives its `doors`. The answer is `T`'s block at the top
level, west to east.

This is the reference of the same-algorithm benchmark (`../../docs/algorithms.md`), the model of
the Go and Rattle ports, with a cell as a level-0 block (Rattle's idea): one function measures the
floors and every level above them.

A path that leaves a child and comes back is covered: the parent's graph holds all children and
all links between them.

**The assumption, and its check.** Four doorways describe a block only if nothing can pass through
the other cells of its outer wall. Every child on the wall has its own middle doorways there, so a
block's outer wall has k^L openings, not four. `sideDoor` checks it for every block: a union-find
over the block's graph, then every component that holds two or more outer-wall doorways must not
hold one off the middle (otherwise a path could enter or leave there). The reference computes only
the blocks `T` uses and refuses the first that fails with `errSideDoor` (wrapping
`aoc.ErrUnsupported`); the naive version marks a failing block `bad` and fails only if `T` depends
on it, which is the same set. At level 1 this refuses a floor corner on the border or an opening off
the middle that reaches another opening, and allows a dead-end opening off the middle. On our input
and the example every block that `T` depends on passes, at every level: the off-middle doorways
always lead into closed-off pockets. This is the same observation as in the Rust and Ruby notes
(at most one live port per side), but there the code keeps a general list of ports per block; we
check the property and keep four fixed doorways instead.

The tolerance: blank lines (one or more, also with spaces) between grids, `\r\n`, whitespace
around the input and around each line, and a plan written right below its header without a blank
line.

**Versions.**

- **Brute force** (`bruteForce(input, n)`, the literal first version): build the map for n
  expansions (side k^(n+2)) and run a BFS from every open cell of the left column. It refuses maps
  over 2²⁴ cells (`errTooLarge`), so it handles the example up to n = 3 and our input only at n = 0.
  It is the oracle in the tests and races the others at n = 0 in `BenchmarkNoExpansion`.
- **Naive** (`PartOneNaive`): the block idea in its first form: every room at every level, the
  floors measured by a BFS from each doorway with their own side-door check, a fresh scratch graph
  per block, a full Dijkstra from all four middle doorways.
- **Reference** (`PartOne`): only the blocks `T` actually uses, one scratch graph reused for all
  blocks, the floors as blocks of cells, Dijkstra from three middle doorways to the end.

**What changed for the shared reference (2026-12-19).** The floors were measured by BFS
(`roomDoors`) and the parser demanded one middle opening per wall; now a floor is a block of cells,
measured and checked like every other level (walled middle doorways and dead-end side openings are
accepted, connected side openings refused). The optimised version's two shortcuts went too:
Dijkstra only between doorways the union-find had found connected, and stopping once the targets
were settled (the latter had gained 0.6 %, as Rust found too). Rattle's version has neither.

Complexity: levels × rooms × (k² union-find + up to 3 Dijkstras on 4k² nodes, O(k² log k)).

## Best variant

For the "best per language" benchmark (`../../docs/algorithms.md` covers only the reference),
`PartOneBest` in [`day12/best.go`](../day12/best.go) restores the optimised version from before
2026-12-19 beside the reference: the floors measured by BFS (`roomDoors`), only the blocks `T`
uses, and Dijkstra only between middle doorways the side-door union-find found connected, stopping
once its targets are settled. A failing block fails the answer only if `T` uses it, as in the
naive version.

It keeps the narrower contract of that time: every floor plan must be open exactly in the middle
of each outer wall, so a walled middle doorway or any opening off the middle,
even a dead end, is malformed (`aoc.ErrInput`) where the reference accepts it or refuses it with
`errSideDoor`. The tests run it on the inputs inside that contract (the examples, hand-made
schematics, a random set without walled doorways, `bestAtDepth` against the brute force) and
check that it rejects the others; `TestAcceptedAnswers/part1-best` checks the real input.

Go 1.27.5, Apple M4 Pro, real input, `-count 3`, load average 3.3–3.9 (other agents running), so
**provisional**: reference 13.9–14.1 ms, 365 kB, 670 allocs; **best 10.1–10.5 ms**, 475 kB,
851 allocs (1.35× faster).

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `make bench DAY=12` (`-benchmem`), load average 13–15 (other
agents running, so provisional):

| Version | Time | Memory | Allocations |
|---|---|---|---|
| naive: every room, every level, full Dijkstra × 4 | 24.9 ms | 14.6 MB | 7,415 |
| optimised: only what `T` needs, connected pairs, symmetric, early stop | 12.1 ms | 0.51 MB | 1,281 |
| brute force, no expansions | 0.40 ms | 0.33 MB | 756 |
| naive, no expansions | 3.3 ms | 2.0 MB | 1,933 |
| optimised, no expansions | 0.25 ms | 0.51 MB | 1,272 |

Re-measured after a clean-up (shared helpers, a BFS queue that keeps its buffer, checked additions
in Dijkstra), alternating with the previous build, load 6–8, `-count 2` twice:

| Version | Before | After |
|---|---|---|
| naive | 20.3–20.7 ms, 7,414 allocs | 20.5–21.0 ms, 6,984 allocs |
| optimised | 10.35–10.47 ms, 1,281 allocs | 10.46–10.55 ms, 851 allocs |
| optimised, no expansions | 0.19–0.20 ms, 1,272 allocs | 0.18–0.19 ms, 842 allocs |

The times are within the noise (≈ 1 %); the queue that keeps its buffer saves 430 allocations per
run (`queue = queue[1:]` lost its capacity and regrew).

**Reference** (cells as level-0 blocks, three full Dijkstras), measured with the other days of
the shared rewrite: old and new test binaries run alternately on 2026-12-19 (`-bench /optimised
-count 3`, two rounds), load average 14 falling to 4 while other agents worked, so
**provisional**: 14.0–14.5 ms and 0.36 MB, 670 allocations (the version before, with BFS floors,
connected pairs and early stopping: 10.2–11.5 ms in the same runs). Without expansions the gap is
larger, 1.30–1.41 ms against 0.17–0.18 ms: measuring a floor as a block of cells means Dijkstra
over 4k² doorway nodes instead of a BFS over k² cells, and that is most of the work at that size.
Both stay well within the other ports' range.

For comparison, from their docs of 2026-12-13, before the shared references (current numbers: `docs/benchmarks.md`): 
Rust 7.7 ms, Ruby + YJIT 158 ms optimised and 152 ms fast (sequential
re-measurement), Ruby naive 670 ms.

The first naive version counted the components in `sideDoor` with two maps per block; it took
28 ms and 18 ms optimised (load ≈ 25, 6,479 allocations per optimised run). Replacing the maps
with per-root counters in the scratch graph (both versions share `sideDoor`) brought the
optimised version to about 10.5 ms (1,288 allocations); the naive version profits too, so the
naive numbers above already include it. The rest of the 2× between the versions was fewer
Dijkstras, about a third (counted; only connected pairs, symmetry, only `T` at the top), and the
reused scratch graph (the naive version allocates 14.6 MB of graphs). An array instead of a map
for room names in the parser made no measurable difference (10.4 → 10.3 ms) and is kept because it
reads just as well.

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
- **Early stopping** gained almost nothing: without it 10.58 ms against 10.52 ms (0.6 %, load ≈ 10),
  as Rust found too. The targets sit on the far side of the block, so Dijkstra visits most of it
  anyway. Dropped with the shared reference.

## Profiling

`make profile DAY=12` (both benchmarks, before the shared reference, so "optimised" is now
`best.go`):

- **CPU:** of our code, Dijkstra (`dijkstra` with the heap's `pop` and `push`) is the largest
  part, then the brute force, `roomDoors` (4 BFSs per room), and `sideDoor` with `find`.
  A large share of the samples is the runtime (`kevent`, `madvise`, `pthread_cond_*`): the
  garbage collector, mostly for the naive version's per-block graphs.
- **Heap** (`-sample_index alloc_space`): `newBlockGraph` (naive: a fresh graph per block) and
  `roomDoors` (a distance array and a queue per room) lead, then the parser and the brute force's
  map. The optimised version allocates 0.5 MB per run, mostly parsing and `roomDoors`.

## Tests

`go test ./day12 -v`:

- the example with eight expansions (every version);
- the example at 0 expansions = 40 (from the puzzle text) for brute force, naive and reference,
  and at 1–2 expansions all three must agree;
- the real input at 0 expansions: brute force against both hierarchical versions (no literal);
- a 1 × 1 workshop (one floor cell): 0 steps, also for the brute force at eight expansions;
- a walled-off centre: no answer; walled middle doorways (no way in from the left; a corridor that
  still crosses), against the brute force;
- openings off the middle that connect (two openings, one off the middle, a floor corner):
  `errSideDoor`; dead-end openings off the middle: answered, against the brute force;
- a straight corridor (Ts along the middle row of the plan, a closed room elsewhere):
  5^(n+2) − 1 steps, checked at n = 0, 2 and 8;
- `\r\n`, extra blank lines, surrounding and leading whitespace and a plan without a blank line
  after its header;
- malformed inputs (`aoc.ErrInput`): empty input, no room `T`, an undefined name, a room defined
  twice, a grid that is not square, grids of different sides, an even side, an unknown character,
  a bad header, a missing floor;
- a schematic whose doorways all connect, so blocks can be crossed through off-middle doorways:
  `errSideDoor` from both versions, while the brute force still walks it (8 steps at n = 0);
- the brute force refuses the example at eight expansions (`errTooLarge`);
- 200 random puzzle-like schematics (`rand.NewPCG(2026, 12)`; k = 3 or 5, 1–4 rooms plus a closed
  room on every off-middle border position of every plan, so the four-doorway property holds; a
  tenth of the floors' middle doorways walled): brute force, naive and reference agree at 0–2
  expansions, naive and reference at eight. The test asserts that both answers and no-answer cases
  occur; 200 more without walled doorways add the best variant;
- `TestAcceptedAnswers`: the accepted answer on the real input (skipped without it).

Breaking the optimised version on purpose (one extra step in every block distance) turns eight
tests red.

**Integer range.** Distances are `int` (64-bit), far from 2⁶³ ≈ 9.2 · 10¹⁸ on our input. The worst
case grows by up to about k² per level, so an adversarial input could overflow; Dijkstra checks every addition (`aoc.Add`) and returns
`aoc.ErrOverflow` instead of a wrong number. The "unreachable" value `-1` never enters an addition.
