# Day 2: Fulminating Farmland (Go)

Solution: [`day02/day02.go`](../day02/day02.go) · tests and benchmarks:
[`day02/day02_test.go`](../day02/day02_test.go) · other languages:
[Rust](../../rust/docs/day02.md), [Ruby](../../ruby/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Waypoints along a line repeat in six colours, red, orange, yellow, green, blue, violet (`roygbv`),
and a robot starts on a red one. The input is a program, one line of colour letters: for each
letter the robot moves forward to the next waypoint of that colour (1–5 steps, or a full lap of 6
for its own colour). Part one: the total distance. Part two: the program may be reordered, and the
robot always takes the remaining instruction that moves it farthest; the total distance again.
ASCII whitespace (space, tab, `\n`, `\r`, form feed) is skipped anywhere in the program; an empty
program travels 0 in both parts (an empty sum); any other character is malformed input
(`aoc.ErrInput`), a vertical tab or a Unicode space included.

**Shared contract (2026-12-19).** For the same-algorithm benchmark (`../../docs/algorithms.md`)
every port reads the program the same way. Go used to trim the program and reject whitespace
inside it, and an empty program had no answer (`aoc.ErrNoAnswer`); now whitespace is skipped
anywhere (as in Rust, Ruby and Rattle) and the empty program travels 0. The algorithms did not
change: every port already used the per-letter distance and the closed form.

## The Go solution

A table `step[a][b] = (b − a + 5) mod 6 + 1` gives the distance from colour `a` to colour `b`.

- **Part one, naive** (`PartOneNaive`): parse the program into a `[]byte` of colour indices, then
  walk the ribbon one waypoint at a time until the colour matches. O(6n).
- **Part one, optimised** (`PartOne`): one pass over the input, byte → colour (or whitespace, to
  skip) through a `[256]int8` table and `step` for the distance. O(n), no allocation.
- **Part two, naive** (`PartTwoNaive`): count the colours (`tally`), then simulate: at every
  step try the six colours and take the farthest one still available. O(6n).
- **Part two, optimised** (`PartTwo`): count the colours with the same `tally` (one pass through
  the byte table, no allocation; both part-two versions share it), then a closed form: with `n`
  instructions and `c` the first colour after red that occurs (orange = 1 … violet = 5), the
  distance is `6n − (6 − c)`, or `6n` when the program is all red. O(n) for counting + O(6).
  Idea seen in community solutions, see [`community.md`](community.md); derived and checked here:
  - The farthest a different colour can be is 5 (the colour just behind), and its own colour is 6.
    So the robot first uses up its own colour, then jumps to the nearest colour *behind* it that
    is still left and uses that one up, and so on: it visits the colours present in the order
    r, v, b, g, y, o, each block once (a colour, once left, is empty).
  - Every instruction costs 6, except the first of each non-red block: a jump `k` colours back
    costs `6 − k`. The jumps together go back from red (0, i.e. 6) to the last colour visited,
    the lowest non-red `c`, so their `k` add up to `6 − c` and the total is `6n − (6 − c)`.
  - Statement examples: `rybryb` (n = 6, c = yellow = 2) 36 − 4 = 32; `vrvbvg` (c = green = 3)
    36 − 3 = 33. The 300 random programs over random colour subsets (some all red, some without
    red) agree with the naive simulation.

  The first optimised version walked the blocks instead (at most six jumps, with a helper
  `farthest` that searched back from the robot's colour); the formula replaces that loop and the
  helper (`day02.go` 171 → 159 lines) at the same speed, see below. The Rust solution uses the
  same formula.

## Best variant

The shared reference changed only the input contract (whitespace skipped anywhere, the empty program 0), not the algorithm or its cost, so **best = reference** (`PartOne`/`PartTwo`; no `best.go`). The "best per language" benchmark uses the `optimised` sub-benchmarks.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench -benchmem -count 3`, load average ≈ 20 (other
agents running in parallel), so **provisional**:

| Version | Part one | Part two | Memory | Allocations |
|---|---|---|---|---|
| naive | 6.0 µs | 11–18 µs | 1,152 B / 0 B | 1 / 0 |
| **optimised** | **0.79–0.99 µs** | **1.1–1.5 µs** | 0 B | 0 |

Later, once both part-two versions shared the table-based `tally` (the naive one had counted the
parsed `[]byte` before), the naive part two dropped from 7.1 µs and 1 allocation to 5.4 µs and
none; the optimised one stayed at 0.88–0.90 µs (alternating runs, load ≈ 7.5–8.4).

The closed form against the block walk, test binaries built before and after the change and run
alternately (`-bench PartTwo/optimised -count 3`, three rounds each, load 6.1 → 5.9): block walk
836–850 ns, closed form 830–871 ns with one outlier at 926 ns, 0 B and 0 allocations both. No
measurable difference: counting the bytes dominates both, the formula is kept because it is
shorter and says why the answer is what it is.

The first optimised version reused the naive parser (`[]byte` copy of the program, 1 allocation):
3.4 µs / 3.0 µs (part one / two) in the same run where the naive versions took 4.4 / 12.5 µs (load
≈ 6). Reading the string through the byte table instead removed the allocation and most of the
time. For comparison: Rust 0.85 µs / 0.84 µs, Ruby + YJIT 9.9 µs / 1.45 µs (final versions, their
docs).

After the shared contract (whitespace skipped anywhere, the empty program 0), old and new test binaries run alternately on 2026-12-19 (`-bench /optimised -count 3`, two rounds), load average 14 falling to 4 while other agents worked, so **provisional**: part one 0.66 µs (0.55–0.62 µs before), part two 0.91–0.92 µs (0.88–0.96 µs before), still
0 B and 0 allocations: the table lookup now also marks whitespace, so the loop has one more
compare per byte.

## Profiling

Profiles of the optimised benchmarks (`go test ./day02 -bench /optimised -cpuprofile …
-memprofile …`, the same as `make profile DAY=02` but written to a temporary directory, since
other agents profile in the same tree): `PartOne` and `PartTwo` themselves hold 93 % of the CPU
samples, `farthest` (the block walk's helper, since replaced by the closed form) 1 %; the rest is
runtime. The heap profile shows only the profiler's own
buffers: the solution allocates nothing.

## Tests

`go test ./day02 -v`: the example from `data/examples` for each part (both versions), the further
examples from the statement (three for part one, four for part two), an empty program (0),
single instructions (r, o, v), ASCII whitespace around and inside the program, other characters
rejected (`x`, capitals, a vertical tab, a no-break space, non-ASCII), 300 random programs over random
subsets of the colours where the optimised versions must agree with the naive ones, and the
accepted answers on the real input (skipped without it).

Integer range: the distance is at most 6 per instruction, so `int` (64-bit) holds it for any
program that fits in memory.
