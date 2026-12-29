# Day 9: Peaceful Parlor (Ruby)

Solution: [`lib/advent_of_code/day09.rb`](../lib/advent_of_code/day09.rb) · tests:
[`test/day09_test.rb`](../test/day09_test.rb) · benchmark: [`bench/day09.rb`](../bench/day09.rb) · other
languages: [Rust](../../rust/docs/day09.md), [Go](../../go/docs/day09.md),
[Swift](../../swift/docs/day09.md), [Kotlin](../../kotlin/docs/day09.md),
[Python](../../python/docs/day09.md), [Elixir](../../elixir/docs/day09.md),
[Elm](../../elm/docs/day09.md), [Rattle](../../rattle/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A grid of tiles: an obstruction `#`, a damaged tile `.` and traces `|`, `-`, `F`, `7`, `L`, `J`.
Each trace links exactly two of its four neighbours, and links must match on both sides; nothing
leads into an obstruction or out of the grid. Every damaged tile is in fact also a trace, we just
do not know which one. The print time of a trace is the cost of its shape (`|` 2, `-` 3, `F` 5,
`7` 7, `L` 11, `J` 13) times `1 + row + 1000 · column` (counted from zero).

- **Part 1:** deduce every damaged tile that follows from its neighbours and sum the print times
  of all known traces.
- **Part 2:** repair *all* tiles so that the traces form one closed loop through every free tile
  (a Hamiltonian cycle with prescribed pieces) and sum the print time of the whole board.

Contract: malformed input (empty, rows of different lengths, an unknown character) raises
`ArgumentError`. A board that contradicts itself gives nil in both parts; part two gives nil
also when there is no loop, more than one, or no free tile at all (as in the Go port).

## Algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)) is this port's
design: **decide links, not shapes.** A shape is exactly the pair of its links, so it is enough to
decide "linked / cut" for every link between two free neighbours. One rule per free tile: with two
links the open ones are cut; when links plus open links are exactly two, the open ones are linked;
more than two links or fewer than two possible is a `Contradiction`. This is arc consistency on
the shape sets (which is what `part_one_naive` computes), but links are simpler to work with.

`Board` keeps the grid as one array framed by obstructions (a neighbour is one addition away),
directions as bits, and two masks per tile (linked, open); a queue of tiles to settle starts
with **all** free tiles (a prototype that queued only changed tiles never checked tiles next to
an obstruction that are forced from the start). `Circuit < Board` adds the **loop rule**: linked
traces form paths with known ends, and a link that would close a path into a loop is cut until
that loop covers every free tile. When deduction runs out, `Circuit#repairs` tries the first open
link both ways (linked on a copy, cut here) and stops at the second complete board, so part two
answers only a unique loop. On our input deduction alone decides the whole loop; the search never
starts.

Complexity: every link is decided once and each decision queues two tiles, so deduction is
O(tiles); the backtracking is exponential in the worst case.

**Known limit: the search is not bounded.** The real input never needs it, but an unfavourable board keeps it busy, and
every guess copies the board and recurses. Made-up boards, Ruby 4.1.0 + YJIT, stopped after 20 s (2026-12-28, Apple M4
Pro, load 5–8, four at a time, so rough): two empty 7 × 7 rooms with a wall of 2 or 10 000 columns between them, and an
empty 9 × 9 board, all over 20 s; an empty 100 × 100 board raises `SystemStackError`. A remedy: a budget of copied cells,
as in `go/day09/day09.go` (`searchBudget`), an explicit stack instead of recursion, and the chessboard check of Swift
and Kotlin.

## Best variant

None: the reference is this port's own design, already its fastest; counting up to two loops
(2026-12-19) cost nothing measurable (part 1 7.4 → 7.3 ms, part 2 8.5 → 8.6 ms, our own warm loop,
load average 3.4–4.2, provisional).

## Naive version

`part_one_naive` keeps a list of possible shapes per tile and sweeps the whole grid, dropping
shapes no neighbour agrees with, until stable. `part_two_naive` is `SweepingCircuit`: the same
rules as `Circuit`, deduced by whole-grid sweeps instead of the queue, so it mainly guards the
queue; the tests check repaired boards independently of the rules. Both were written after the
accepted answers as cross-checks, not as first versions.

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | 684.63 ms | 14.37 ms | – |
| 2 | 24.58 ms | 17.01 ms | – |

The reference is 48× faster than the naive version in part 1 and 1.45× in part 2 (on the Mac 42× and
1.5×).

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, `rake 'bench[9]'`, real input, 2026-12-09 on a busy machine, so preliminary:

| Function | YJIT | without YJIT (`YJIT=0`) |
|---|---|---|
| `part_one_naive` (shape lists, sweeps) | 290 ms | 575 ms |
| `part_one` | **6.9 ms** (42×) | 19.4 ms |
| `part_two_naive` (`SweepingCircuit`) | 12.5 ms | 42.9 ms |
| `part_two` | **8.3 ms** (1.5×) | 23.5 ms |

Optimisation steps of `Board`, each measured with benchmark-ips:

| Step | `part_one` | `part_two` |
|---|---|---|
| first `Board`: `@tiles` as a `String`, open directions via `DIRECTIONS.sum { … }` | 15.1 ms | 16.6 ms |
| `@tiles` as an array of characters (`String#[]` allocates a string per call) | 12.4 ms | 14.3 ms |
| `settle` returns early for a settled tile (most pops), after the contradiction check | 9.7 ms | 11.2 ms |
| queue filled only after laying the known traces; `print_time` only over free tiles | 8.8 ms | 10.3 ms |
| open directions: a Boolean `obstructed` array and one pass per direction | 7.5 ms | 9.0 ms |
| `@direction = @step.invert` instead of the linear `@step.key(...)` | 7.2 ms | 8.4 ms |
| split into `Board`/`Circuit`, shared `Day09.print_time` (kept for readability) | 7.5 ms | 8.7 ms |
| `tile / @width` and `tile % @width` instead of `divmod` (no pair array) | 7.0 ms | 8.1 ms |

The open-directions step alone (microbenchmark): a block with `sum` per tile 3.55 ms, bytes
2.13 ms, a Boolean array 2.15 ms, spelled-out conditions 1.65 ms, one pass per direction over the
Boolean array 0.90 ms. Allocations per run dropped from 6.9 MB / 156,000 objects to
2.1 MB / 20,600 (almost all of them the one-character strings from `chars`).

Rejected:

| Attempt | Result | Why rejected |
|---|---|---|
| `@step` and `OPPOSITE` as arrays indexed by the direction bit | −5 % | unreadable |
| `each_direction` inlined into `settle` | −3.5 % | noise, duplicated code |
| not queueing the tile being settled (as in Rust) | +28 % slower | cause not found |
| FIFO queue (`shift`) instead of a stack (`pop`) | ±0 % | `pop` is simpler |
| skipping settled tiles before the contradiction check | same | would miss a contradiction |
| connectivity prune after deduction (2026-12-12) | random boards 33 → 48 ms, real input 7.4 → 11.4 ms | halves the search but runs at every node |
| branching at a path end instead of the first open link | as many `repairs` calls | adds a line for nothing |
| returning `false` instead of raising `Contradiction` | – | a check after every `link`/`cut`/`settle`; the exception reads as "this board is impossible" |

## Tests

`test/day09_test.rb`: the three examples, the deduced board of the first one (`Board#to_s`),
contradictions of every kind (nil in every version), boards with no or several loops (nil in part
two), boards without free tiles, malformed input, and 120 random boards (`Random.new(2026)`): a
random loop of 2 × 2 blocks merged along a spanning tree, with a share of tiles hidden. Every
version must agree with the naive one, and repaired boards are checked by `assert_repaired`,
independently of the solution's rules (given tiles kept, links match, one walk visits every free
tile, the print time adds up). The test also checks that enough random boards need guessing to
cover the backtracking.

## Spinel

Compiles without changes and gives CRuby's answers on the real input, the examples and extra boards
(2026-12-09 and 2026-12-12; again on the current code in the 2026-12-19 run of
[`../../docs/benchmarks.md`](../../docs/benchmarks.md), which checks the answers), including
exceptions as control flow, `dup` with `initialize_copy` and the `Board`/`Circuit` inheritance. The
print times stay far below 2⁶³.
