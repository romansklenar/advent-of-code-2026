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
missing anchor or target light, anchors that fit no placement, two placements that disagree, or a
target between integer points: no answer (`aoc.ErrNoAnswer`).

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

**Placement (part two).** The squares must stay squares, so the grid lands on the plane by a
similarity: rotation by any angle and scale together are one complex factor z, plus a shift, and
possibly a flip first (conjugation). With grid cells as Gaussian integers g = column + i·row, anchor
1 fixes the shift, anchor 2 fixes z = e₂ / d₂ = e₂·conj(d₂) / |d₂|² (for each handedness), anchor 3
must then satisfy e₃·|d₂|² = e₂·conj(d₂)·d₃, and the target is p₁ + e₂·conj(d₂)·d_t / |d₂|², which
must divide exactly. All in integers, no floats. When both handednesses fit (collinear anchors),
they must agree on the target. Rotation by any angle is more than the statement asks for (it speaks
of rotating and flipping the grid), at no cost. `PartTwo` passes the statement's anchors and target
2026; the tests call the unexported `locate` (with `embed` or `embedNaive`) with the example's.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input (1,569 lines, 1,681 lights = 41²), `go test -bench . -benchmem`,
load average ≈ 20–26 (several agents running in parallel), so **provisional**:

| Version | Part one | Part two | Memory | Allocations |
|---|---|---|---|---|
| naive: maps of sets, two BFS | 1.5–2.4 ms | 1.7–1.9 ms | 908 kB | 5,210 |
| first optimised: row walk, a slice of neighbours per light | 515 µs | 484 µs | 337 kB | 5,092 |
| **optimised:** row walk, `[4]int` neighbours, pre-sized | **190–310 µs** | **280 µs** | 254 kB | 16 |
| rejected: a slice indexed by ID instead of the ID map | 150 µs | – | 277 kB | 24 |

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
anchors, scaled / mirrored / tilted placements (z = 2, −2, 2 + i), anchors that fit no placement,
coincide, miss, repeat a light or put the target between integer points, collinear anchors (an
ambiguous target vs. a target on their line), even grids without a middle, wires listed twice and
`\r\n`, empty input, ten malformed wirings (wrong counts, a diagonal, two swapped lights, words,
empty list, self-wire, no dash, negative IDs) plus one with the right counts but a wire moved,
100 random shuffled grids where the optimised versions must agree with the naive ones
(`rand.NewPCG(2026, 6)`), random odd grids with a known middle and a known placement of every
light, and the accepted answers on the real input (skipped without it).

Integer range: placement multiplies three coordinate differences (`e₂·conj(d₂)·d_t`), so grid
sides and anchor coordinates up to about 10⁶ fit in `int` (64-bit); the real ones are below 100.
