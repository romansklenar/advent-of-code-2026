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
An empty program has no answer (`aoc.ErrNoAnswer`); any other character is malformed input
(`aoc.ErrInput`).

## The Go solution

A table `step[a][b] = (b − a + 5) mod 6 + 1` gives the distance from colour `a` to colour `b`.

- **Part one, naive** (`PartOneNaive`): parse the program into a `[]byte` of colour indices, then
  walk the ribbon one waypoint at a time until the colour matches. O(6n).
- **Part one, optimised** (`PartOne`): one pass over the trimmed string, byte → colour through a
  `[256]int8` table and `step` for the distance. O(n), no allocation.
- **Part two, naive** (`PartTwoNaive`): count the colours (`tally`), then simulate: at every
  step try the six colours and take the farthest one still available. O(6n).
- **Part two, optimised** (`PartTwo`): count the colours with the same `tally` (one pass through
  the byte table, no allocation; both part-two versions share it), then jump in blocks. The farthest target is always the robot's own colour (6), so it first uses up
  all of those; then it moves to the farthest colour still left (one before it, then two before,
  …) and uses that one up. A colour, once left, is empty, so there are at most six jumps: O(n)
  for counting + O(36).

The Rust solution goes one step further and turns the block walk into a closed formula
(`6n − (6 − c)` for the lowest non-red colour `c` present); our block walk computes the same in a
handful of steps, so the formula would not be measurable.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The valid cross-language table, measured sequentially after review: [`benchmarks.md`](benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input (<redacted> instructions), `go test -bench -benchmem
-count 3`, load average ≈ 20 (other agents running in parallel), so **provisional**:

| Version | Part one | Part two | Memory | Allocations |
|---|---|---|---|---|
| naive | 6.0 µs | 11–18 µs | 1,152 B / 0 B | 1 / 0 |
| **optimised** | **0.79–0.99 µs** | **1.1–1.5 µs** | 0 B | 0 |

Later, once both part-two versions shared the table-based `tally` (the naive one had counted the
parsed `[]byte` before), the naive part two dropped from 7.1 µs and 1 allocation to 5.4 µs and
none; the optimised one stayed at 0.88–0.90 µs (alternating runs, load ≈ 7.5–8.4).

The first optimised version reused the naive parser (`[]byte` copy of the program, 1 allocation):
3.4 µs / 3.0 µs (part one / two) in the same run where the naive versions took 4.4 / 12.5 µs (load
≈ 6). Reading the string through the byte table instead removed the allocation and most of the
time. For comparison: Rust 0.85 µs / 0.84 µs, Ruby + YJIT 9.9 µs / 1.45 µs (final versions, their
docs).

## Profiling

Profiles of the optimised benchmarks (`go test ./day02 -bench /optimised -cpuprofile …
-memprofile …`, the same as `make profile DAY=02` but written to a temporary directory, since
other agents profile in the same tree): `PartOne` and `PartTwo` themselves hold 93 % of the CPU
samples, `farthest` 1 %; the rest is runtime. The heap profile shows only the profiler's own
buffers: the solution allocates nothing.

## Tests

`go test ./day02 -v`: the example from `data/examples` for each part (both versions), the further
examples from the statement (three for part one, four for part two), an empty program
(`ErrNoAnswer`), single instructions (r, o, v), surrounding whitespace and `\r\n`, other characters
rejected (`x`, capitals, inner spaces and newlines, non-ASCII), 300 random programs over random
subsets of the colours where the optimised versions must agree with the naive ones, and the
accepted answers on the real input (skipped without it).

Integer range: the distance is at most 6 per instruction, so `int` (64-bit) holds it for any
program that fits in memory.
