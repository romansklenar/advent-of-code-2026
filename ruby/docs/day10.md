# Day 10: Icy Expanse (Ruby)

Solution: [`lib/advent_of_code/day10.rb`](../lib/advent_of_code/day10.rb) ·
tests: [`test/day10_test.rb`](../test/day10_test.rb) · benchmark: [`bench/day10.rb`](../bench/day10.rb) ·
Rust version: [`rust/docs/day10.md`](../../rust/docs/day10.md)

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

### What the input looks like

Before writing the solution we measured the input with a throw-away script: 5 regions with
4, 12, 5, 3 and 2 robots. The walls split each region into *rooms* (connected floor areas), every
room is a tree (no cycles) and holds exactly one robot and one shelter. Room sizes: 31, 17, 31,
127 and 1,151 tiles. The example has as many shelters as robots in each region and, by eye, one
robot per room as well. So robots never meet: part 1 is the sum of
every robot's distance to its shelter, and part 2 is a search over the robots' *joint position*
(a tuple of tiles), which has up to 17¹² ≈ 5.8 · 10¹⁴ values in the 12-robot region.

## The Ruby solution

**Parsing (`product`, `rooms`, `room`, `flood`).** `split(/\n[ \t]*\n/)` cuts the regions
(after deleting `\r`), `split` the rows. A region must be a rectangle of `#.@S`, otherwise
`ArgumentError`. The rows are joined into one list of bytes framed by a wall on every side, so
every tile has four neighbours at offsets `-width, width, -1, 1` and the edge of the map acts as a
wall. For every robot `flood` lists its room's tiles in breadth-first order from the robot, so
the robot is tile 0 of its room, and then a `Room` holds:

- `moves[direction][tile]`: the tile a move leads to (the same tile when a wall is in the way);
- `distances[tile]`: the distance to the nearest shelter of the room (one breadth-first search
  from all shelters at once; nil when the room has none);
- `shelters`: the room's shelter tiles.

`flood` raises `ArgumentError` when it meets a second robot: two robots in one room are outside
our model (they could block each other, see "Model limits").

**Part 1:** `rooms.sum { |room| room.distances[0] }` per region, nil when a robot has no shelter.
O(tiles) per region.

**Part 2: A\* search over joint positions (`Broadcast`).** One broadcast moves every robot by at
most one tile, so two estimates of the instructions still needed never overshoot:

- the *farthest robot's* distance to a shelter, and
- the *hardest pair* of robots: the exact fewest broadcasts that shelter two given robots together.
  `Pair` computes it for every pair of tiles of two rooms by a breadth-first search backwards from
  every pair of shelters (a tile's predecessors under a move are `sources[direction][tile]`).
  A pair that can never be sheltered together from some tiles has nil there, and the search
  drops such positions at once (and answers nil when it happens at the start).

The estimate is the larger of the two. It changes by at most one per broadcast (it is
*consistent*), so A\* finds the optimum the first time it takes a fully sheltered position
from the queue. Priorities are small integers, so the queue is an Array of *buckets*
`queue[moves made + estimate]` instead of a heap. A joint position is one Integer: a mixed-radix
number whose digit `i` is robot `i`'s tile (the start is 0). The fewest known moves to each
position live in a flat Array indexed by the position when there are at most 2²² positions
(regions 1, 4, 5), otherwise in a Hash; both answer `[]` and `[]=` the same way, so the search
does not care which one it has.

Pair tables are built only for pairs of small rooms (product of sizes ≤ 1,024): regions 1, 2
and 3. The 127- and 1,151-tile rooms of regions 4 and 5 would need tables of 16,129 and
1.3 million entries, which cost more than they save (measurements below).

**Complexity:** part 2 is exponential in the number of robots in the worst case (the joint state
space is the product of the room sizes); in practice A\* with these estimates expands
1,597 positions in the 12-robot region and 132,375 in region 5 (2 robots, an answer of 469).

### Model limits (deliberate)

- **One robot per room.** Two robots in one room raise `ArgumentError` in *both* parts. Part 1
  could ignore collisions and solve an assignment problem (the Rust version does, with a bitmask
  DP), but part 2 cannot, and our input never has it. We prefer one model for both parts.
- **A room without a shelter** gives nil in both parts; **a region without robots** needs
  0 instructions, so the product is 0 (the literal reading of the task); **no region at all**
  (empty input) gives nil.
- **The edge of the map is a wall** (we frame the grid). The Rust version rejects an open border
  instead; both give the same answers on closed maps.
- **Unsolvable regions** (two robots that a shared instruction never shelters together, e.g. one
  needs "left", the other "right", and every move takes the other off its shelter) give nil: the
  joint state space is finite, so the search ends.

## Optimisations and measurements

Attribution: A\*, the bucket queue, per-room tile numbering and the pair tables were in our own
prototypes before we read the Rust notes; the dense Array for up to 2²² positions (the same
threshold as in Rust) was adopted after reading them.

Ruby 4.0.10, YJIT on, real input, 2026-12-12. **The numbers are provisional:** other agents were
working on the machine at the same time, the 1-minute load average was 7.5–9 during the
benchmarks (up to 19 during an early measurement, which we repeated). The lead re-measures later.

### Part 2

| Version | Total | Region 1 (4 × 31) | 2 (12 × 17) | 3 (5 × 31) | 4 (3 × 127) | 5 (2 × 1,151) |
|---|---|---|---|---|---|---|
| prototype: plain breadth-first search over joint positions (Arrays) | 37 s, region 2 cut off by a 3 M-position cap | 27 | aborted at depth 21 with 4.4 M positions | 35 | 72 | 469 |
| **naive:** A\* with "farthest robot", positions as Arrays in a Hash (`BroadcastNaive`) | 1.33–1.42 s | 19 ms | 441 ms | 90 ms | 84 ms | 517 ms |
| positions as Integers, dense Array or Hash, `each_with_index` loops | ~360 ms | 9.5 ms | 188 ms | 33 ms | 37 ms | 110 ms |
| + pair tables (pairs ≤ 2¹⁵ tiles) | ~210 ms | 2.7 ms | 26 ms | 2.7 ms | 12 ms | 167 ms² |
| + `Integer#times` instead of `each_with_index`, no `divmod` | 76–82 ms | 2.0 ms | 13.7 ms | 2.4 ms | 11.7 ms | 50 ms |
| **final** `part_two` (pairs ≤ 1,024) | **79.7 ms** (bench) | 1.9 ms | 13.7 ms | 2.4 ms | 11.9 ms | 50 ms |
| `part_two_fast` (`while` loops) | **71.7 ms** (bench, 1.11× faster) | 1.8 ms | 12.4 ms | 2.3 ms | 9.8 ms | 41 ms |

² Region 5 has no pair tables, so this is the same search as the row above; that run was taken
at load 11, the row above at a quieter moment.

Per-region times are single warm runs outside benchmark-ips, so their sums differ a little from
the benchmark totals.

Expanded positions, counted in the throw-away prototypes of the same search (each popped from the queue and moved in four directions): with the
"farthest robot" estimate alone 3,977 / 59,746 / 18,527 / 22,351 / 132,375 per region; with pair
tables 415 / 1,597 / 167 / 255 (with the 127² tables) / 1,095 (with the full 1,151² table).

Why:

- **The first plain search was hopeless.** The number of joint positions reachable from the start
  grows about twice per step in the 12-robot region; after 21 of the 28 needed steps it had
  4.4 million. A\* with an estimate is the "first straightforward version" that finishes, so it is
  `part_two_naive`. (It was later rewritten on top of the `Room` tables shared with the optimised
  version, which made it faster but did not change the algorithm.)
- **Integers instead of Arrays as positions (3–4×).** No Array per position, no hashing of
  Arrays, and for up to 2²² positions no hashing at all: a flat Array indexed by the position.
- **Pair tables (region 2: 188 → 33 ms).** The farthest robot is a weak estimate when twelve
  robots must agree on one instruction sequence; the hardest pair is much closer to the truth
  (37× fewer expansions in region 2). The 66 tables of 289 entries cost about 4 ms to build.
- **`Integer#times` instead of `each_with_index` (2.7×).** `Integer#times` is written in Ruby, so
  YJIT compiles the loop together with its block; `each_with_index` is C that calls the block, and
  `position.divmod(size)` allocated a two-element Array per robot per position. This was the
  single biggest constant-factor gain, the same lesson as on day 4.
- **`while` loops (`part_two_fast`, 1.11–1.15×).** The remaining overhead of the block calls.
  Kept as the fast twin (project convention); the readable version stays the main one.

#### Rejected attempts

- **Pair tables for every pair.** Region 5 needs a 1,151² = 1.3 M entry table, whose backward
  search is as expensive as solving the region: 50 → 258 ms.
- **Pair tables for the 127-tile rooms (limit 2¹⁵ instead of 2¹⁰).** Region 4 then expands 255
  instead of 22,351 positions, but building the three 16,129-entry tables costs as much as it
  saves (12.4 vs 11.7 ms); in total 82 vs 79 ms.
- **Hash only (no dense Array).** 93 vs 81 ms: region 5 is 66 vs 50 ms with a Hash. Region 4 is the
  other way round (9.3 ms with a Hash vs 11.7 ms with a 2-million-entry Array, which costs more to
  allocate than its few positions need). We kept one threshold rather than tuning it to our input.
- **Last in, first out within a bucket** (dive towards the goal on the current cost contour):
  region 2 14 → 11 ms, region 5 unchanged; about 3 % in total, not worth a less obvious loop.
- **Marking expanded positions instead of recomputing the estimate on pop, and merging the
  "move" and "farthest robot" loops:** 65.5 vs 66.5 ms for the `while` version, noise.
- **Identical rooms counted once** (the Rust version does it): not tried. According to the Rust
  notes no two rooms of our input are identical, so it would only add code.

### Part 1

| Version | Time (bench) | Allocated (one run) |
|---|---|---|
| tiles as a String, `tiles[index] == "#"`, Hash of seen tiles and tile numbers | 2.20 ms | 1.74 MB, 30,299 objects |
| **final:** tiles as bytes (`String#bytes`), Arrays instead of Hashes | **1.03 ms** | 719 kB, 591 objects |
| naive (an extra breadth-first search from every robot) | 1.22 ms | |

`String#[]` makes a new one-character String for every tile we look at; an Array of Integers
does not allocate. Part 1 is almost only parsing: building the rooms takes ~95 % of it.

## Tests

`bundle exec rake test TEST=test/day10_test.rb` (15 tests, ~0.1 s). Every assertion runs the
naive, optimised and (part 2) fast version:

- the example (48,384 and 11,424) and each of its three regions on its own (28/36/48, 21/16/34);
- small hand-made regions: one robot in a corridor; two robots that need opposite moves (part 1:
  2, part 2: nil); a robot waiting against a wall on its shelter while another walks on; the
  nearer of several shelters; a room without a shelter (nil); a region without robots (0);
  empty input (nil); a map without a wall frame; CRLF and blank lines with spaces;
- malformed regions raise `ArgumentError`: ragged rows, an unknown tile, two robots in one room
  (next to each other and further apart);
- six rooms of 13 tiles (13⁶ > 2²² positions), so the Hash branch runs even without the real
  input (the only real region that uses it, region 2, is skipped when the input is missing);
- **an independent oracle:** 150 random regions (`Random.new(10)`: one to four rooms side by
  side, random walls, the robot anywhere in its room, mostly one or two shelters, sometimes none)
  checked against a plain breadth-first search over grid coordinates that knows nothing about
  rooms, tile numbering or estimates. Of the 150, 65 are solvable, 27 have shelters but can never
  be aligned and 23 need more broadcasts than the farthest robot's distance;
- 50 random multi-region inputs (`Random.new(2026)`): all versions agree (`assert_versions_agree`).

The bounds (Hash, nil from an unsolvable pair, the robot not in the first tile of its room) are
exactly where a shared bug would hide, which is why the oracle does not reuse any solution code.
`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

`bundle exec rake 'profile[10]'` (stackprof, wall clock):

- **Part 1:** `room` 13 % self (72 % total), `flood` 12 %, `breadth_first` 10 %, `Array#each`,
  `select` and `map` the rest; GC 2 %. memory_profiler: 719 kB in 591 objects (the byte list, the
  per-room tables), nothing retained.
- **Part 2:** `Broadcast#broadcast` 42 % self, `estimate` 17 %, `Integer#times` 15 %, `unpack` 7 %,
  the pair tables (`Pair#fewest_moves`, `each_source`) 7 % in total; GC under 1 %.
  memory_profiler: 39.7 MB in 49,665 objects, nothing retained. Most of it are the dense
  "fewest moves" Arrays (8 bytes × 0.9 / 2.0 / 1.3 million positions in regions 1, 4 and 5).

## ActiveSupport

None. Everything used is core Ruby (`String#bytes`, `Array#combination`, `Array#product`,
`Integer#times`, `Struct`).

## Spinel

`bundle exec rake 'spinel:check[10]'` passes: the day compiled with Spinel **unchanged**, and the
binary gives CRuby's answers on the real input and the example. (Only those two inputs run under
Spinel: the nil answers, `ArgumentError` and the region without robots are tested in CRuby only.) Constructs no earlier day had
used all worked: classes with instance variables and a subclass (`BroadcastFast < Broadcast`)
inside a `module_function` module, an instance variable that is an Array or a Hash depending on
the size, Arrays walked with `each` while they grow, `yield` from nested blocks, `String#bytes`,
`Array#combination` and `#product`.

Warm times (`rake 'spinel:bench[10]'`, same load as above, provisional):

| Part | Version | CRuby + YJIT | Spinel | CRuby / Spinel |
|---|---|---|---|---|
| 1 | optimised | 1.02 ms | 0.51 ms | 2.0× |
| 1 | naive | 1.21 ms | 0.69 ms | 1.8× |
| 2 | optimised | 77.7 ms | 72.7 ms | 1.1× |
| 2 | naive | 1,265 ms | 413 ms | 3.1× |
| 2 | fast | 67.3 ms | 69.8 ms | 1.0× |

Part 2 hardly gains from Spinel: once YJIT compiles the `times`/`while` loops over small Integer
Arrays, there is little left that native code does better.

**Overflow (Spinel raises on Int64 overflow).** A joint position is a number below the product
of the room sizes: 17¹² ≈ 5.8 · 10¹⁴ at most in our input, far below 2⁶³ ≈ 9.2 · 10¹⁸, and the
product itself is computed (for the dense/Hash choice) before any position. A region with, say,
16 rooms of 17 tiles (17¹⁶ ≈ 4.9 · 10¹⁹) would overflow in Spinel and turn into Bignums in CRuby
(correct but slow, and such a search would not finish anyway). The product of the regions'
answers (<answer> and <answer> here) is far from the limit too.

## Comparison with Rust

The Rust solution (`rust/docs/day10.md`) also ends with A\* over packed joint positions and a bucket
queue, but with the "farthest robot" estimate only and a `u128` key; it takes 12.5 ms for
part 2. Ruby with pair tables expands far fewer positions in region 2 (1,597 vs 59,746), and still
needs ~80 ms, most of it in region 5 (2 robots, 132,375 expansions), where neither language has a
better estimate.

## Sequential re-measurement

The numbers above were taken while other agents were running. The valid ones (2026-12-12, days
10–12 one after another, including CRuby + YJIT vs. Spinel) are in [`benchmarks.md`](benchmarks.md)
and [`spinel.md`](spinel.md).
