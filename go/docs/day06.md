# Day 6: Obscured Airfield (Go)

Solution: [`day06/day06.go`](../day06/day06.go) · tests and benchmarks:
[`day06/day06_test.go`](../day06/day06_test.go) · other languages:
[Rust](../../rust/docs/day06.md), [Ruby](../../ruby/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input lists wires between lights, one light per line: `ID-ID,ID,...` (a wire may be listed
from one end or both). Together they form a square n×n grid in which every light is wired to its
orthogonal neighbours, but the lines are shuffled and the IDs say nothing about positions.
Part one: the ID of the light in the middle of the grid. Part two: the grid is placed on the plane
so that lights 1, 2 and 3 land on three given points (the statement gives one set of points for the
real input and another for the example); the answer is the point `x,y` of light 2026.

Our input policy: wiring that is not exactly an n×n grid (wrong number of lights or wires, a
light with more than four wires, a wire between non-neighbours, a light wired to itself, a
non-numeric or negative ID, an empty list) is malformed (`aoc.ErrInput`). No middle (even n), a
missing anchor or target light, anchors that fit no placement (lights are one unit apart), or two
placements that disagree: no answer (`aoc.ErrNoAnswer`).

## The Go solution

**Embedding (part one and the first step of part two).** Both versions first check that the
counts fit a grid: n² lights and 2n(n−1) wires. After the embedding, every wire must join two
cells at distance 1. With the counts right and every light on its own cell, that proves the wiring
*is* the grid.

- **Naive** (`embedNaive`): a `map[int]map[int]bool` of neighbour sets. Take the corner c0 (two
  wires) with the smallest ID and a corner c1 at distance n−1 from it, then breadth-first distances
  d0, d1 from both. The light in row r, column c is r + c steps from c0 and r + (n−1−c) from c1, so
  r = (d0 + d1 − (n−1)) / 2 and c = (d0 − d1 + (n−1)) / 2. Maps for distances and cells.
- **Optimised** (`embed`: `parse`, then `graph.layout`): lights numbered in order of appearance (one `map[int]int` from ID
  to index, pre-sized to the line count), neighbours in a fixed `[4]int` array per light instead
  of a slice. Lay the grid out row by row: row 0 starts at a corner and keeps taking the first unplaced
  neighbour with at most three wires (the edge), each later light is the first unplaced
  neighbour of the light above it. In a grid that neighbour is the only one (the row above is
  fully placed); the code does not check that, because the final check that every wire joins
  adjacent cells rejects any wiring where taking the first one mattered. O(lights + wires), 16 allocations.

Both are `embedder` functions (`input → embedding`), and the parts take one as a parameter:
`PartOne` is `middle(input, embed)`, `PartOneNaive` is `middle(input, embedNaive)`, and likewise
`locate` for part two, so the two versions of a part differ in nothing else. Both verify the
wires with one `adjacent(cell, cell)`.

Part one reads the cell (n/2, n/2).

**Placement (part two): the 8 orientations.** Lights are one unit apart, so the grid lands on the
plane by one of the 8 turns and flips of the square and a shift. `place` tries each orientation
(`orient`: bit 2 swaps the axes, bits 0 and 1 negate x and y): the shift that takes anchor 1 to its
point must take anchors 2 and 3 to theirs as well. The target lands where every fitting
orientation puts it; none, or two that disagree (anchors in a line), is no answer. All in `int`,
the products of the old version are gone. `PartTwo` passes the statement's anchors and target
2026; the tests call the unexported `locate` (with `embed` or `embedNaive`) with the example's.

**Before the shared reference (until 2026-12-19)** the placement was a similarity: grid cells as
Gaussian integers, a complex factor z from two anchors (rotation by any angle and a scale), the
third anchor to pick the handedness, the target required to divide exactly. More general than the
puzzle (which only turns and flips the grid) and it multiplied three coordinate differences. For
the same-algorithm benchmark (`../../docs/algorithms.md`) every port now tries the 8 orientations,
which fit `int64` without care and are simpler; Ruby and Rattle already did. A scaled or tilted
placement is now no answer. The embedding (the row-by-row layout with the full grid check) was
already the reference and did not change.

## Best variant

Best = reference: there is no `best.go` for this day, and the "best per language" benchmark
uses `PartOne`/`PartTwo`. Part one did not change in the shared-reference rewrite, and in part two
only the placement changed, which is constant time after the embedding. On 2026-12-19 we timed part
two with the old similarity placement against the reference (`-count 3`, real input, load average
≈ 3–3.5, so **provisional**): 181–187 µs against 181–184 µs, with the same memory (one allocation
fewer). That is no difference, so the old code was not brought back.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench . -benchmem`, load average ≈ 20–26 (several
agents running in parallel), so **provisional** (part two's placement is microseconds either way,
so these hold for the 8 orientations too):

| Version | Part one | Part two | Memory | Allocations |
|---|---|---|---|---|
| naive: maps of sets, two BFS | 1.5–2.4 ms | 1.7–1.9 ms | 908 kB | 5,210 |
| first optimised: row walk, a slice of neighbours per light | 515 µs | 484 µs | 337 kB | 5,092 |
| **optimised:** row walk, `[4]int` neighbours, pre-sized | **190–310 µs** | **280 µs** | 254 kB | 16 (part two 18) |
| rejected: a slice indexed by ID instead of the ID map | 150 µs | – | 277 kB | 24 |

With the 8 orientations (2026-12-19), old and new test binaries run alternately on 2026-12-19 (`-bench /optimised -count 3`, two rounds), load average 14 falling to 4 while other agents worked, so **provisional**: part one 174–182 µs, part two
176–186 µs, against 177–181 µs and 175–181 µs for the similarity in the same runs: no difference,
the embedding is all the work.

The rejected row is about 20 % faster, but an ID of 10¹² would allocate a terabyte; the map keeps
any ID valid (the Rust solution falls back to a hash map for sparse IDs, we stay with one
version). For comparison: Rust 42 µs / 55 µs, Ruby + YJIT 622 µs / 754 µs (their docs). Rust
parses bytes by hand into an array indexed by ID; most of our remaining time is the ID map and
`strings.FieldsSeq`/`strconv.Atoi`, and the part is already well under a millisecond.

## Profiling

`make profile DAY=06`:

- **CPU:** over a third of the samples are the runtime (`kevent`, `madvise`, thread wake-ups),
  i.e. garbage collection of the naive version's maps. Of the code: map iteration and access
  (`maps.(*Iter).Next`, `mapaccess2_fast64`: the naive BFS over neighbour sets) and
  `strings.FieldsSeq` (parsing, both versions).
- **Heap** (`alloc_space`): `parse` (the ID map, the ID and neighbour slices) leads for the
  optimised version; the naive one allocates a set per light and its distance maps.

## Tests

`go test ./day06 -v`: the example (part one; part two with the example's anchors and light 7;
without light 2026 the real part two has no answer), every example light placed by the example's
anchors, shifted / mirrored / turned placements (a quarter and a half turn, turned and mirrored),
anchors that fit no placement (too far apart, on one point, a scaled grid), miss or repeat a light,
collinear anchors (an ambiguous target vs. a target on their line), even grids without a middle, wires listed twice and
`\r\n`, empty input, ten malformed wirings (wrong counts, a diagonal, two swapped lights, words,
empty list, self-wire, no dash, negative IDs) plus one with the right counts but a wire moved,
100 random shuffled grids where the optimised versions must agree with the naive ones
(`rand.NewPCG(2026, 6)`), random odd grids with a known middle and a known (turned) placement of
every light, and the accepted answers on the real input (skipped without it). Both versions share
`place`; they differ in the embedding.

Integer range: placement only negates, swaps and adds coordinates, far inside `int` (64-bit).
