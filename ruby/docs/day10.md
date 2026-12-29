# Day 10: Icy Expanse (Ruby)

Solution: [`lib/advent_of_code/day10.rb`](../lib/advent_of_code/day10.rb) · tests:
[`test/day10_test.rb`](../test/day10_test.rb) · benchmark: [`bench/day10.rb`](../bench/day10.rb) · other
languages: [Rust](../../rust/docs/day10.md), [Go](../../go/docs/day10.md),
[Swift](../../swift/docs/day10.md), [Kotlin](../../kotlin/docs/day10.md),
[Python](../../python/docs/day10.md), [Elixir](../../elixir/docs/day10.md),
[Elm](../../elm/docs/day10.md), [Rattle](../../rattle/docs/day10.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a few *regions* separated by blank lines. Each region is a grid of walls (`#`),
floor (`.`), robots (`@`, standing on floor) and shelters (`S`). A robot moves one tile up, down,
left or right per instruction and never into a wall. For every region we want the fewest
instructions after which every robot stands on a shelter of its own; the answer is the product of
these minima over all regions.

- **Part 1:** every instruction goes to one robot of our choice.
- **Part 2:** every instruction is *broadcast* to all robots of the region. A robot that can make
  the move makes it (even off a shelter it already reached); a robot facing a wall stays put.

Contract:
- **One robot per room** (a room is a connected floor area). This is an assumption about the
  input, shared by every port and true of ours and the example; two robots in one room raise
  `AdventOfCode::Unsupported` in both parts. (Part 1 alone would then be an assignment problem,
  solved in Rust's best variant with a bitmask DP; part 2 would have to let robots block each other.)
- A region must be a rectangle of `#.@S`, else `ArgumentError`. The edge of the map is a wall
  (as in Rust's reference; its best variant panics on an open border).
- nil: a room without a shelter, two robots a broadcast never shelters together, or empty input.
  A region without robots needs 0 instructions, so the product is 0.

## Algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)). With one robot per
room, robots never meet. Each robot's room is flood-filled once into a `Room`: its tiles numbered
from the robot, a move table and every tile's distance to the nearest shelter (one breadth-first
search from all shelters).

- **Part 1:** the sum of every robot's distance to its shelter. O(tiles).
- **Part 2:** A\* over the robots' *joint position*, packed into one Integer (a mixed-radix number,
  digit *i* is robot *i*'s tile), with the fewest known moves in a Hash. The estimate is the larger
  of the farthest robot's distance and the hardest pair: the exact fewest broadcasts that shelter
  two robots together, from a table built by a backwards breadth-first search (`Pair`) for every
  pair of rooms whose sizes multiply to at most 4,096 (`PAIRED`). Both never overshoot, and a
  broadcast lowers them by at most one, so the first sheltered position taken from the queue is optimal.
  The queue is an Array of buckets by moves made + estimate, each bucket a stack. A pair that can
  never be sheltered together prunes the position (nil at the start).

Complexity: part 2 is exponential in the number of robots in the worst case (the joint space is
the product of the room sizes); with the pair tables A\* expands few positions, except in a region
of large rooms, where no pair table helps.

## Best variant

Part one: the reference. Part two: `part_two_best`, the search from before the shared reference,
as `BroadcastBest < Broadcast`: the fewest moves in a flat Array when there are at most 2²² joint
positions, pair tables only up to a size product of 1,024 (it overrides `pair_tables`, since a
constant resolves where it is written), and buckets walked in order. Measured 2026-12-19, our own
warm loop (median per call) under CRuby + YJIT, best and reference alternating in one process on
the real input, load average 3.8–4.9, so provisional: part 2 87 → 78 ms (1.1×).

## Naive version

`part_one_naive` runs an extra breadth-first search from every robot; `part_two_naive`
(`BroadcastNaive`) is A\* with only the farthest-robot estimate and joint positions as Arrays. A
plain breadth-first search over joint positions did not finish (the reachable positions roughly
double per step), so A\* is the simplest version that does.

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best | parallel (Ractors) |
|---|---|---|---|---|
| 1 | 2.33 ms | 2.00 ms | – | – |
| 2 | 3.47 s | 164.16 ms | 142.31 ms | 90.75 ms |

The reference is 1.2× faster than the naive version in part 1 and 21× in part 2; the best variant
gains another 1.15×, and the Ractors 1.6× over the best ([`lessons.md`](lessons.md), section 9).

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, YJIT, real input, 2026-12-12, load average 7.5–9, so provisional. These predate the
shared reference; the reference took part 1 1.0 → 1.0 ms and part 2 79 → 86 ms (our own warm
loop, load average 3.4–4.2, 2026-12-19).

| Part 2 | Total |
|---|---|
| plain breadth-first search over joint positions (Arrays) | did not finish |
| naive: A\* with "farthest robot", positions as Arrays in a Hash | 1.33–1.42 s |
| positions as Integers, dense Array or Hash, `each_with_index` loops | ~360 ms |
| + pair tables | ~210 ms |
| + `Integer#times` instead of `each_with_index`, no `divmod` | 76–82 ms |

- **Integers as positions (3–4×):** no Array per position, no hashing of Arrays.
- **Pair tables (7× in the region with the most robots):** the farthest robot is a weak estimate
  when many robots must agree; the hardest pair needs 37× fewer expansions there.
- **`Integer#times` (2.7×):** written in Ruby, so YJIT compiles it with its block;
  `each_with_index` calls the block from C, and `divmod` allocated a pair per robot per position.
- **Shared-reference changes:** a Hash only instead of the dense Array (95.9 vs 80.1 ms);
  `PAIRED` 1,024 → 4,096 (a limit of 2¹⁵ cost as much to build as it saved, 82 vs 79 ms; a table
  for the largest rooms costs more than solving the region, 50 → 258 ms); LIFO buckets (about 3 %
  faster).

| Part 1 | Time (bench) | Allocated |
|---|---|---|
| tiles as a String, Hashes of seen tiles and numbers | 2.20 ms | 1.74 MB |
| tiles as bytes, Arrays instead of Hashes | **1.03 ms** | 719 kB |
| naive | 1.22 ms | |

`String#[]` allocates a one-character String per tile looked at. Part 1 is almost all building
the rooms.

Rejected:
- **`part_two_fast`** (`while` loops, about 55 more lines): 1.11–1.19× in CRuby, about 1.0× in
  Spinel; removed for readability on 2026-12-12.
- **Marking expanded positions and merging the move and estimate loops:** noise (65.5 vs 66.5 ms).
- **Identical rooms counted once** (as in Rust's best variant): not tried.

Rust's best variant uses the farthest-robot estimate only with a `u128` key and took 12.5 ms for
part 2 when this was written; most of Ruby's time goes to the region with the largest rooms, where neither has a better
estimate.

## Tests

`test/day10_test.rb`, every version of each part: the example and each of its regions, small
hand-made regions (opposite moves, waiting against a wall, no shelter, no robots, no wall frame,
CRLF), malformed regions, robots sharing a room (`Unsupported`), rooms too big for a pair table,
many rooms, 150 random regions against an independent oracle (a plain breadth-first search over
grid coordinates that knows nothing about rooms or estimates), and 50 random multi-region inputs
where all versions agree.

## Parallel variant

`part_two_parallel` (`lib/advent_of_code/parallel.rb`) solves each region in a Ractor of its own:
on 4 or more cores 1.5–1.6× faster than the best variant (139 → 87 ms on the VM, 2026-12-28), capped
by the largest region; CRuby only. Details: [`lessons.md`](lessons.md), section 9.

## Spinel

Compiles unchanged and gives CRuby's answers on the real input and the example (2026-12-12, before
the shared reference). Warm times then (`rake 'spinel:bench[10]'`, provisional): part 1 1.02 ms in
CRuby + YJIT vs. 0.51 ms in Spinel (2.0×), part 2 77.7 vs. 72.7 ms (1.1×), the naive part 2 1,265
vs. 413 ms (3.1×); checked again on the current code in the 2026-12-19 run of
[`../../docs/benchmarks.md`](../../docs/benchmarks.md), which checks the answers. A joint position
stays far below 2⁶³ on our input; a region of, say, 16 rooms of 20 tiles would overflow in Spinel
(CRuby goes on with Bignums, but such a search would not finish anyway).
