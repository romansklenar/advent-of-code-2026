# Day 10: Icy Expanse

Solution: [`src/bin/10.rs`](../src/bin/10.rs) · benchmark: [`benches/day10.rs`](../benches/day10.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

The "from day 9 on" workflow: solve, pass the examples, verify independently and submit.
Optimisations, tests, review and this documentation came only after acceptance. The first star was
accepted at 6:02, the second at 6:17.

## Part 1

**Task:** the input consists of several regions separated by a blank line. Each region is a grid of
corridors (`.`), crystals (`#`, impassable), robots (`@`) and shelters (`S`). The robots are sent
individual commands (up, down, left, right). We look for the smallest number of commands after
which every robot stands in its own shelter. The answer is the product of these minima over all
regions. The example from the puzzle has three regions with minima 28, 36 and 48; the product is
48,384 (`data/examples/10.txt`).

### Input analysis

Before I started writing the solution, I measured the input with a Python script. There are 5
regions, with 4, 12, 5, 3 and 2 robots. The mazes in every region are **trees**: the number of
passages between tiles is exactly `tiles − components`, so they have no cycles. Every connected part
(component) contains **exactly one robot and one shelter**. So the robots cannot meet, and the
minimum of a region is a plain sum of the distances robot → its shelter.

### Algorithm 1: BFS + assignment via bit masks (`part_one_naive`, `min_assignment`)

The solution, however, does not rely on "one robot per component":

1. a BFS over the grid from every robot gives the distances to all shelters (an unreachable shelter
   has `u32::MAX`);
2. the cheapest assignment of robots to distinct shelters is computed by dynamic programming over
   masks of occupied shelters (`assign`). Robot `k` chooses a shelter when `k` shelters are occupied.
   The complexity is O(2^S · S), where S is the number of shelters in the region; for 12 shelters
   that is 49,000 steps.

This model ignores robot collisions (it is a lower bound). On the input, however, it is exact,
because the robots are in different components. If there were more of them in one component, they
could get in each other's way in the corridors of the tree, and the model could return a number
that is too low.

### Optimisations and why

| Step | `part_one` (benchmark) | Why |
|---|---|---|
| naive (`part_one_naive`) | 22.6 µs | starting point |
| assignment per component + shared BFS buffer (`part_one`, `min_assignment_split`) | 19.0 µs (−17 %) | see below |
| after `/simplify`: one BFS (`bfs`), cost row without a helper vector, faster parser | 17.9 µs | fewer allocations |

- **Splitting by components.** Robots from different components never compete for the same
  shelter, so it is enough to run the DP for each component separately. A component is identified
  by its first reachable shelter. In the second region (12 robots) the 2¹² masks thus turn into 12
  DPs over a single shelter.
- **One distance buffer per region**; after each BFS it is reset only where it was written to. The
  queue is a `Vec` with a head index instead of a `VecDeque`.

The rest of the time is parsing (5.3 µs after `/simplify`) and the BFS itself. More work here does
not pay off.

### Independent verification

A Python script (`python3 -I`) works differently: it finds the components, checks that each has
one robot and one shelter, and adds up the BFS distances between them. The result is the same: the
same distance for every region and the same product.

### Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-10).

## Part 2

**Task:** a command is now broadcast **to all robots of a region at once**. Whoever can move in that
direction moves; whoever hits a wall stays put. We look for the shortest common sequence of commands
after which all robots stand in shelters at the same time. A robot that is already in a shelter can
leave it again with the next command. Examples: 21, 16 and 34.

Since every robot has its own component, they never collide, and the state of a region is just a
tuple of robot positions. Each robot is thus a deterministic automaton over the alphabet
{U, D, L, R}, and we look for the shortest word that brings all automata to a shelter. In general
this is a hard problem (automata intersection), and it need not even have a solution. Two mazes may
never "line up", and then the answer is `None`.

### Model (`robots`, `Robot`)

For each robot, the tiles of its component are numbered locally in BFS order, i.e. by distance from
the robot. The robot has number 0, so the initial state is all zeros. A transition table
`step[tile * 4 + direction]` is precomputed, along with a list of which local tiles are shelters (a
component may have several; the nearest one counts). A robot's position fits into `bits` bits, and
the whole state is packed into a single `u128`.

Limits of the model:

- **two robots in one component:** they could get in each other's way in the corridors, which the
  model cannot handle, so `robots` fails with an error message (`panic!`);
- **a robot without a shelter:** this is fine, the search then returns `None`. So `None` only means
  "no solution exists".

### Algorithm 1: BFS over joint states (`part_two_naive`, `broadcast_naive`)

Layer-by-layer breadth-first search with an `FxHashSet` of visited states. The goal (all robots in a
shelter) is checked as soon as a state is inserted. It is correct and simple, but the number of
reachable states grows exponentially with the number of robots. The second region (12 robots, each
in a maze of 17 tiles, 17¹² ≈ 5.8 · 10¹⁴ possible states) took **62 s**. The whole computation took
63.5 s, and the answer was correct.

### Independent verification before submitting

The whole second region could not be computed directly in Python, so the verification had three
parts:

1. **Regions 1, 3, 4 and 5:** a separate BFS in Python (a different representation: tuples, tiles
   numbered by BFS) gave the same minimum for each of them. I simulated the command sequences it found directly on
   the grid, and all of them end with the robots in shelters.
2. **Lower bound for region 2:** the minimum for any subset of robots is a lower bound for the whole
   region. I greedily kept adding the robot that raised the subset minimum the most. A subset of 7
   robots already needs 28 commands.
3. **Upper bound for region 2:** depth-first search with pruning by the largest distance to a
   shelter found the sequence `DDDDRRDDRUULLUURRRDRDDLLDDRR` (28 commands). A simulation on the
   grid confirmed it.

Both the lower and the upper bound are 28, so the product of the five region minima (the accepted answer) is
verified.

### Algorithm 2: IDA* (`broadcast_ida`, the version in the part two commit)

The verification script showed that depth-first search with a good lower bound is much faster than
BFS:

- **The lower bound** is the largest of the robots' distances to the nearest shelter. One command
  moves each robot by at most one tile, so the bound never overestimates. The distances are
  computed by a backward BFS over the transition graph (`to_shelter`), because a move is a function
  tile → tile.
- **The length limit** starts at the lower bound of the state where all robots are at the start.
  Depth-first search prunes branches where the bound exceeds the remaining budget. When it finds
  nothing, it increases the limit by 1.
- **A memory of failures** `failed[state]` holds the largest budget with which the state failed.
  Whatever failed with budget b also fails with a smaller one.
- **Duplicate robots:** robots with identically shaped mazes move identically, so only one of them
  is tracked (`distinct`). There are none on our input; the test `test_identical_mazes_count_once`
  checks it on an artificial region.

With a `Vec<u16>` key it took 0.78 s. After packing the state into a `u128` (no allocations and no
hashing of vectors) 0.18 s. The weak spot is region 5: 2 robots, a path 469 commands long. IDA*
repeats the search for every limit from the lower bound up to 469 and takes 163 ms there. Moreover,
IDA* cannot detect that no solution exists: it would increase the limit forever.

### Algorithm 3 (final): A* with a bucket queue (`part_two`, `broadcast_astar`)

A* with the same lower bound. The priority f = g + h is a small integer, so instead of a heap an
array of buckets `buckets[f]` is enough. `best[state]` holds the shortest known path to a state.
When a state takes at most 22 bits (regions 1, 4 and 5), `best` is a plain array of 2²² entries
(16 MB) indexed directly by the state; otherwise it is an `FxHashMap`. The bound is *consistent*:
one move changes it by at most 1. Therefore the first goal state popped is optimal, and no state has
to be processed again. Unlike IDA*, nothing is repeated, and A* also terminates on an unsolvable
region, because there are finitely many states.

### Optimisations and why (measured per region, release)

| Region (robots × tiles) | BFS (naive) | IDA* `Vec` | IDA* `u128` | dense BFS | **A*** |
|---|---|---|---|---|---|
| 1 (4 × 31) | 41 ms | 2.3 ms | 1.6 ms | 18.8 ms | 1.6 ms |
| 2 (12 × 17) | 62 s | 19.4 ms | 12.7 ms | – (17¹² states) | 20.6 ms |
| 3 (5 × 31) | 334 ms | 5.7 ms | 2.8 ms | 101 ms | 2.9 ms |
| 4 (3 × 127) | 77 ms | 17.9 ms | 2.1 ms | 26.3 ms | 2.6 ms |
| 5 (2 × 1151) | 58 ms | 723 ms | 163 ms | 17.9 ms | 16.5 ms |
| **total** | **63.5 s** | **0.78 s** | **0.18 s** | – | **44 ms** |

Changes to A* after `/simplify` (benchmark, the whole of part two):

| Step | `part_two` |
|---|---|
| A* with `FxHashMap` (state before `/simplify`) | 19.2 ms |
| + array instead of hash map for states up to 22 bits, goal recognised from `g == f`, step and bound in one pass, `entry` instead of `get` + `insert` | **12.5 ms** (−35 %) |

Almost all of the speed-up comes from the array instead of the hash map. Region 5 has over 140,000
states, and A* only inserts and compares most of them, so hashing was the most expensive operation
there. The other three changes together cut about 8 %, and each on its own would be lost in the
noise.

In the benchmark (warmed-up machine, no process start-up) `part_two` takes 12.5 ms. The benchmark
compares the naive BFS only on the example (1.43 ms vs 0.11 ms), because on the real input a single
measurement would take a minute.

### Rejected attempts

- **Dense BFS** (the state as a number in a mixed-radix system, visited states in a bitmap instead
  of a hash set). It won only in region 5, where the state space is small (1,151² = 1.3 million)
  and the path is long. Elsewhere it searches far too many states, and region 2 does not fit into
  memory. A combination of dense BFS and IDA* would give about 37 ms, but it would require two
  algorithms and a hand-tuned threshold between them. A* at 44 ms is just as good with a single
  method.
- **IDA* as the final solution:** it is somewhat faster on region 2 (12.7 vs 20.6 ms), but slow on
  a long path (region 5), and it does not terminate on an unsolvable input.
- **`u64` keys instead of `u128`:** the state fits into 60 bits, but with our `FxHasher` the hash
  map was slower (27.2 vs 19.8 ms). `finish` returns just the product, so the lower bits of the hash
  depend only on the lower bits of the key, and robots packed into the higher bits cluster. Hashing
  a `u128` (two rounds) mixes better. A better `finish` would also affect days 1, 5, 6 and 7, so we
  did not change it.
- **Making IDA* terminate without a solution:** left unchanged, because it is the submitted version,
  which serves only for comparison. The tests call it only on solvable regions.

### Bug found by the tests

The generated tests revealed that `robots` numbered the tiles in grid order, not by distance from
the robot, while assuming that the robot has local number 0. In the examples and in the real input
every robot stands on the top-left tile of its component, so it happened to fit, and the submitted
answer is correct. In general, though, the search would start somewhere other than where the robot
stands. Now the tiles are ordered by distance from the robot.

### Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-10).

## Tests

- `test_part_one`, `test_part_two`: the examples from the puzzle for the naive and the fast version,
  and in part 2 also IDA* and A* for each region;
- `test_part_one_split_matches_naive`: 300 random inputs in which components have 1–3 robots, so the
  DP with several robots in one component is tested too;
- `test_part_two_versions_agree`: 200 random inputs with one robot per component. Of the 404
  regions, 292 are solvable and 112 unsolvable, and 297 have at least two robots. A* must agree with
  BFS, including on `None`; IDA* is called only on solvable regions;
- `test_identical_mazes_count_once`: three identical mazes side by side are tracked as one robot;
- `test_shared_component_is_not_supported_in_part_two`: two robots in one component make part 2
  fail with an error; `test_part_one_ignores_collisions_in_a_shared_component`: part 1 computes the
  distance-based assignment for them;
- `test_several_shelters_and_none`: a robot with two shelters goes to the nearer one; a robot
  without a shelter returns `None` in all versions;
- `test_crlf_and_robotless_regions`: `\r\n` line endings do no harm. A region without robots needs
  0 commands, so the product is 0 (the literal meaning of the puzzle);
- `test_open_border_panics`, `test_ragged_region_panics`: a region must be a rectangle surrounded by
  `#`, because the BFS computes neighbours by index arithmetic.

Random mazes are created by a random DFS over rooms (a perfect maze = a tree); several of them stand
side by side with a shared wall. The generator is deterministic (`XorShift`).

## Benchmark and profiling

`cargo bench --bench day10` (Apple Silicon, release, real input):

| Function | Time |
|---|---|
| `parse` | 6.4 µs |
| `part_one_naive` | 22.6 µs |
| `part_one` | 19.0 µs |
| `part_two` | 12.5 ms |
| `part_two_ida` (submitted version) | 197 ms |
| `part_two_naive` (example only) | 1.36 ms |
| `part_two` (example) | 92 µs |

(Final values after `/simplify`: `parse` 5.3 µs, `part_one_naive` 21.8 µs, `part_one` 17.9 µs.)

DHAT (`cargo solve 10 --dhat`):

| Part | Total allocated | Peak | Blocks |
|---|---|---|---|
| 1 | 77 kB | 44 kB | 147 |
| 2 (with `FxHashMap`) | 52 MB | 17 MB | 4,981 |
| 2 (array for small states) | 61 MB | 21.6 MB | 4,831 |

In part two the memory is mostly the `best` table and the state buckets. The array for states up to
22 bits takes up to 16 MB (4 bytes × 2²²) and is created anew for each region, which is why the total
allocation grew. For 35 % of the time it is worth it. A `u16` array (the answers are below 65,535)
would halve the memory at the same speed.

## Simplification (2026-12-10)

Apart from the A* changes described above, code review and `/simplify` (four angles) brought:

- **One BFS (`bfs`)** for the naive distances, the split assignment and the part 2 model. The BFS
  also returns the order of visited tiles, so `robots` does not have to sort the tiles by distance.
- **A shared function `neighbours`** for the four neighbours. The order of directions (up, down,
  left, right) is thus written in one place. The function returns an array, not an iterator,
  because on day 9 an iterator slowed the solver down by 45 %.
- **Shared wrappers and computations:** `solve_two` for all three variants of part 2, and `offsets`
  (the bit layout) for the naive BFS and A*.
- **Model limits in one place:** a shared component fails in `robots` with an error, and `None`
  means only "has no solution". The parser does not drop regions without robots.
- **Strict input boundaries:** the parser checks for a rectangle surrounded by `#` and for `\r\n`
  line endings. The conversion of local tile numbers to `u16` is checked, and the DP over masks
  rejects more than 24 shelters.

## Open questions

- If there were more robots in one component, part 1 computes the assignment by distances (ignoring
  collisions) and part 2 fails with an error. Such inputs would require a search over the actual
  positions with collisions.
