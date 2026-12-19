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

Before writing the solution we measured the input with a throw-away script: a handful of regions
with a few to a dozen robots each. The walls split each region into *rooms* (connected floor
areas), every room is a tree (no cycles) and holds exactly one robot and one shelter; most rooms
are small, one region has a few very large ones. The example has as many shelters as robots in
each region and, by eye, one robot per room as well. So robots never meet: part 1 is the sum of
every robot's distance to its shelter, and part 2 is a search over the robots' *joint position*
(a tuple of tiles), whose state space is the product of the room sizes, far too large to walk
in the region with the most robots.

## Shared reference algorithm (2026-12-19)

`part_one` / `part_two` are the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)):
the model below (each robot's room by flood fill; part two A* over the packed joint position).
What changed in part two's `Broadcast`:

- **A Hash for the fewest moves**, no dense Array for small state spaces (`DENSE` is gone):
  dense arrays only where the puzzle bounds the domain.
- **Pair tables up to a size product of 4096** (`PAIRED`, was 1024), as in the other ports.
- **LIFO buckets:** each bucket of the queue is a stack (`pop`) instead of being walked in order.
- **Two robots in one room** raise `AdventOfCode::Unsupported` (was `ArgumentError`) in both
  parts: the shared model has one robot per room.

Timing: our own warm loop under CRuby + YJIT, one process per run, before and after on the same day, load average 3.4–4.2 with other agents running, so provisional: part 1 1.0 → 1.0 ms, part 2 79 → 86 ms.

## Best variant

Part one: none, the best is the reference (the same flood fill as before the shared reference, the
same time). Part two: `part_two_best` brings back the old search as `BroadcastBest < Broadcast`. The
fewest known moves sit in a flat Array indexed by the joint position when there are at most 2²²
positions (else the Hash), pair tables only go up to a size product of 1024, and each bucket of the
queue is walked in order instead of as a stack. It overrides `pair_tables` as well, since a
constant resolves where it is written and the inherited method would see the reference's `PAIRED`.
Two robots in one room raise `Unsupported`, as in the reference (the room flood is shared).

Measured 2026-12-19: our own warm loop (median per call) under CRuby + YJIT, best and reference alternating in one process on the real input, load average 3.8–4.9 with other agents running, so provisional. Part 2 87 → 78 ms (1.1×).

## The Ruby solution

*This section describes the current model and search; what changed on 2026-12-19 is listed in the section above.*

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

`flood` raises `AdventOfCode::Unsupported` when it meets a second robot. **One robot per room is
an assumption about the input**, shared by every port, not something the task guarantees: our
input and the example satisfy it, and the code checks it rather than silently giving a wrong
answer (see "Model limits").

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
`queue[moves made + estimate]` instead of a heap, and each bucket is a stack (`pop`, last in,
first out). A joint position is one Integer: a mixed-radix number whose digit `i` is robot `i`'s
tile (the start is 0). The fewest known moves to each position live in a Hash.

Pair tables are built only for pairs of rooms whose sizes multiply to at most 4,096 (`PAIRED`,
as in the other ports); for large rooms a table costs more than it saves (measurements below).

**Complexity:** part 2 is exponential in the number of robots in the worst case (the joint state
space is the product of the room sizes); in practice A\* with these estimates expands a few
thousand positions in the region with the most robots and over a hundred thousand in the region
with the largest rooms, where no pair table helps.

### Model limits (deliberate)

- **One robot per room (an input assumption).** Two robots in one room raise `Unsupported` in
  *both* parts, so a general input with shared rooms is rejected, not solved. Part 1 has a known
  general solution: the robots are interchangeable and blocking does not change the total (two
  robots that would pass each other can swap roles), so it is a minimum-cost assignment of robots
  to shelters. The Rust version solves it with a bitmask DP; raul-glezz's Ruby solution
  (`Day_10_Icy_Expanse/icy_expanse.rb`, lines 28–77) with the Hungarian algorithm. Part 2 has no
  such shortcut (robots in one room block each other under a shared instruction), and our input
  never has a shared room, so we keep one model for both parts.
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
threshold as in Rust, removed 2026-12-19) was adopted after reading them.

Ruby 4.0.10, YJIT on, real input, 2026-12-12, load average 7.5–9, so provisional. These are the
numbers before the shared reference (dense Array, pair tables up to 1,024, FIFO buckets); since
2026-12-19 part 2 takes about 86 ms (see above).

### Part 2

| Version | Total |
|---|---|
| prototype: plain breadth-first search over joint positions (Arrays) | did not finish (aborted after millions of positions in the region with the most robots) |
| **naive:** A\* with "farthest robot", positions as Arrays in a Hash (`BroadcastNaive`) | 1.33–1.42 s |
| positions as Integers, dense Array or Hash, `each_with_index` loops | ~360 ms |
| + pair tables | ~210 ms |
| + `Integer#times` instead of `each_with_index`, no `divmod` | 76–82 ms |
| `part_two` of 2026-12-12 (dense Array, pairs ≤ 1,024, FIFO) | 79.7 ms (bench) |
| `part_two_fast` (`while` loops), removed for readability on 2026-12-12 | 71.7 ms (bench, 1.11× faster) |

Why:

- **The first plain search was hopeless.** The number of joint positions reachable from the start
  grows about twice per step in the region with the most robots. A\* with an estimate is the
  "first straightforward version" that finishes, so it is `part_two_naive`. (It was later
  rewritten on top of the `Room` tables shared with the optimised version, which made it faster
  but did not change the algorithm.)
- **Integers instead of Arrays as positions (3–4×).** No Array per position and no hashing of
  Arrays.
- **Pair tables (7× in the region with the most robots).** The farthest robot is a weak estimate
  when many robots must agree on one instruction sequence; the hardest pair is much closer to the
  truth (37× fewer expansions there), and the tables of small rooms take a few ms to build.
- **`Integer#times` instead of `each_with_index` (2.7×).** `Integer#times` is written in Ruby, so
  YJIT compiles the loop together with its block; `each_with_index` is C that calls the block, and
  `position.divmod(size)` allocated a two-element Array per robot per position. This was the
  single biggest constant-factor gain, the same lesson as on day 4.

**Changed for the shared reference (2026-12-19):**

- **Dense Array → Hash only.** From 2026-12-12 the fewest moves lived in a flat Array indexed by
  the position when there were at most 2²² positions (`DENSE`), else in a Hash. Hash only was
  1.2× slower in total (95.9 vs 80.1 ms); the shared rule is dense arrays only where the puzzle
  bounds the domain.
- **`PAIRED` 1,024 → 4,096**, as in the other ports. Earlier, a limit of 2¹⁵ (which also covers
  medium rooms) cost as much to build as it saved (82 vs 79 ms); a table for the largest rooms
  is as expensive as solving the region (50 → 258 ms for that region).
- **FIFO → LIFO buckets.** Diving towards the goal on the current cost contour was measured on
  2026-12-12 at about 3 % faster and rejected then as a less obvious loop; the shared reference
  pops each bucket as a stack.

#### Rejected attempts

- **Marking expanded positions instead of recomputing the estimate on pop, and merging the
  "move" and "farthest robot" loops:** 65.5 vs 66.5 ms for the `while` version, noise.
- **Identical rooms counted once** (the Rust version does it): not tried. According to the Rust
  notes no two rooms of our input are identical, so it would only add code.

### Part 1

| Version | Time (bench) | Allocated (one run) |
|---|---|---|
| tiles as a String, `tiles[index] == "#"`, Hash of seen tiles and tile numbers | 2.20 ms | 1.74 MB |
| **final:** tiles as bytes (`String#bytes`), Arrays instead of Hashes | **1.03 ms** | 719 kB |
| naive (an extra breadth-first search from every robot) | 1.22 ms | |

`String#[]` makes a new one-character String for every tile we look at; an Array of Integers
does not allocate. Part 1 is almost only parsing: building the rooms takes ~95 % of it.

### Readability pass (2026-12-12)

The user's rule since 2026-12-12: readability mostly outweighs speed. A `_fast` twin stays only
for a substantial measured gain; at about 1.2× or less it goes. **`part_two_fast` /
`BroadcastFast` removed**: it repeated `broadcast`, `unpack` and `estimate` as `while` loops,
about 55 lines, for 1.11–1.19× in CRuby and about 1.0× in Spinel ([`spinel.md`](spinel.md)).
The input assumption (one robot per room) is stated in the module comment and at the `raise`.

## Tests

*Since 2026-12-19: `test_robots_sharing_a_room_are_unsupported`, `test_rooms_too_big_for_a_pair_table`; the `DENSE` test became `test_many_rooms`.*

`bundle exec rake test TEST=test/day10_test.rb`. Every assertion runs the naive and the
optimised version:

- the example (48,384 and 11,424) and each of its three regions on its own (28/36/48, 21/16/34);
- small hand-made regions: one robot in a corridor; two robots that need opposite moves (part 1:
  2, part 2: nil); a robot waiting against a wall on its shelter while another walks on; the
  nearer of several shelters; a room without a shelter (nil); a region without robots (0);
  empty input (nil); a map without a wall frame; CRLF and blank lines with spaces;
- malformed regions raise `ArgumentError`: ragged rows, an unknown tile;
- two robots in one room (next to each other and further apart) raise `Unsupported`;
- two rooms of 70 tiles, too big together for a pair table, so only the farthest robot guides
  the search;
- six rooms of 13 tiles (13⁶ joint positions);
- **an independent oracle:** 150 random regions (`Random.new(10)`: one to four rooms side by
  side, random walls, the robot anywhere in its room, mostly one or two shelters, sometimes none)
  checked against a plain breadth-first search over grid coordinates that knows nothing about
  rooms, tile numbering or estimates. Of the 150, 65 are solvable, 27 have shelters but can never
  be aligned and 23 need more broadcasts than the farthest robot's distance;
- 50 random multi-region inputs (`Random.new(2026)`): all versions agree (`assert_versions_agree`).

The bounds (nil from an unsolvable pair, the robot not in the first tile of its room, rooms
without a pair table) are exactly where a shared bug would hide, which is why the oracle does not
reuse any solution code. `test/answers_test.rb` checks both parts on the real input against
`data/answers.txt`.

## Profiling

`bundle exec rake 'profile[10]'` (stackprof, wall clock), last run on 2026-12-12:

- **Part 1:** `room` 13 % self (72 % total), `flood` 12 %, `breadth_first` 10 %, `Array#each`,
  `select` and `map` the rest; GC 2 %. memory_profiler: 719 kB (the byte list, the per-room
  tables), nothing retained.
- **Part 2** (still with the dense Arrays): `Broadcast#broadcast` 42 % self, `estimate` 17 %,
  `Integer#times` 15 %, `unpack` 7 %, the pair tables 7 % in total; GC under 1 %. Most of the
  ~40 MB allocated were the dense "fewest moves" Arrays, which the Hash now replaces.

## ActiveSupport

None. Everything used is core Ruby (`String#bytes`, `Array#combination`, `Array#product`,
`Integer#times`, `Struct`).

## Spinel

`bundle exec rake 'spinel:check[10]'` passed on 2026-12-12 (before the shared reference): the day compiled with Spinel **unchanged**, and the
binary gives CRuby's answers on the real input and the example. (Only those two inputs run under
Spinel: the nil answers, the errors and the region without robots are tested in CRuby only.)
Constructs no earlier day had used all worked: classes with instance variables and (until the
readability pass) a subclass inside a `module_function` module, Arrays walked with `each` while
they grow, `yield` from nested blocks, `String#bytes`, `Array#combination` and `#product`.

Warm times on 2026-12-12 (`rake 'spinel:bench[10]'`, provisional): part 1 1.02 ms in CRuby +
YJIT vs. 0.51 ms in Spinel (2.0×), part 2 77.7 vs. 72.7 ms (1.1×), the naive part 2 1,265 vs.
413 ms (3.1×). Part 2 hardly gains from Spinel: once YJIT compiles the `times` loops over small
Integer Arrays, there is little left that native code does better.

**Overflow (Spinel raises on Int64 overflow).** A joint position is a number below the product
of the room sizes, far below 2⁶³ ≈ 9.2 · 10¹⁸ in our input. A region with, say, 16 rooms of 20
tiles (20¹⁶ ≈ 6.6 · 10²⁰) would overflow in Spinel and turn into Bignums in CRuby (correct but
slow, and such a search would not finish anyway). The product of the regions' answers is far
from the limit too.

## Comparison with Rust

The Rust solution (`rust/docs/day10.md`) also ends with A\* over packed joint positions and a bucket
queue, but with the "farthest robot" estimate only and a `u128` key; it takes 12.5 ms for
part 2. Ruby with pair tables expands far fewer positions in the region with the most robots,
and still needs ~80 ms, most of it in the region with the largest rooms, where neither language
has a better estimate.

## Sequential re-measurement

The numbers above were taken while other agents were running. The valid ones (2026-12-12, days
10–12 one after another, including CRuby + YJIT vs. Spinel) are in [`docs/benchmarks.md`](../../docs/benchmarks.md)
and [`spinel.md`](spinel.md). That re-measurement predates the readability pass and the shared
reference: its `part_two_fast` row is of the removed variant.
