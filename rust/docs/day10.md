# Day 10: Icy Expanse

Solution: [`src/bin/10.rs`](../src/bin/10.rs) · benchmark: [`benches/day10.rs`](../benches/day10.rs) ·
other languages: [Go](../../go/docs/day10.md), [Swift](../../swift/docs/day10.md),
[Kotlin](../../kotlin/docs/day10.md), [Python](../../python/docs/day10.md),
[Elixir](../../elixir/docs/day10.md), [Elm](../../elm/docs/day10.md),
[Ruby](../../ruby/docs/day10.md), [Rattle](../../rattle/docs/day10.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is several regions separated by blank lines. Each region is a grid maze of open cells
(`.`), walls (`#`), robots (`@`) and shelters (`S`). A command moves a robot one cell up, down,
left or right; a robot that would hit a wall stays put. For each region we want the fewest
commands that leave every robot on a shelter, and the answer is the product over the regions.

- **Part one:** each command goes to one robot. Example: 28, 36 and 48 per region.
- **Part two:** each command is broadcast to all robots of the region at once. Example: 21, 16
  and 34.

Accepted answers: the gitignored `data/answers.txt`.

## Contract

- Cells other than `#`, `.`, `@`, `S` are malformed (`None`); so is an input without a region.
- Short rows are padded with walls, and the outside of the diagram counts as a wall (so a region
  needs no border of its own). `\r\n` line endings are fine.
- A region without robots needs 0 commands (so the product is 0).
- A robot that can reach no shelter, or a broadcast that can never shelter all robots at once,
  gives `None` (no answer).
- **Two robots in one compartment** (connected open area) are unsupported in **both** parts
  (`None`): they could block each other, which neither part models, and the general assignment
  for part one is unproved. The examples and our input give every robot a compartment of its own.
- Every count is a checked integer; an overflowing product is `None`, never a panic.

## Reference algorithm

The shared reference of [`../../docs/algorithms.md`](../../docs/algorithms.md).

**Compartments** (`compartments`): one BFS flood fill per robot renumbers the cells it reaches
(the robot is local cell 0) and records the move table, the shelters and the distance to the
nearest shelter. O(cells) per region.

**Part one** (`single_moves`): robots in separate compartments never meet, so the answer is the
sum of each robot's distance to its nearest shelter.

**Part two** (`broadcast_moves`): A* over the joint positions, packed into one `u64` (`Layout`;
more than 64 bits is unsupported; plain shifts and masks, allowed for this day by the reference
decision). The heuristic (`Heuristic`) is the maximum of exact sub-problem distances, every robot
alone and every pair whose compartment sizes multiply to at most 4096, each from a backward BFS
(`pair_distances`). A broadcast lowers each term by at most one, so the maximum is consistent
and the first goal popped is optimal; a position from which a term can never finish is pruned.
The queue is one stack per `f`; the cheapest cost per state is in a std `HashMap`.

**Naive twins (test oracles):** `part_one_naive`, a grid BFS per robot with a `HashMap` of
distances; `part_two_naive`, a BFS over the joint grid positions (`Vec` states in a `HashSet`),
exponential, so only for small inputs. Both check the one-robot-per-compartment rule on their own.

## Best variant (`best::part_one_best`, `best::part_two_best`)

The earlier optimised version (notes: `git show 90e72ff:rust/docs/day10.md`).

- **Part one:** one BFS per robot into a reused distance buffer, then a bitmask DP that assigns
  robots to distinct shelters, split by maze component.
- **Part two:** A* with a bucket queue and the farthest-robot bound (from a reverse BFS over the
  move table). Robots with identical mazes are tracked once, the state is a `u128`, and the best
  cost per state is a dense array up to 22 bits of state, otherwise an `FxHashMap`.

Where it differs from the reference:

- input contract: every region must be a rectangle walled in by `#` (it steps by index
  arithmetic), so a ragged or open region panics, where the reference pads it with walls and
  answers; more than 24 shelters in one component (bitmask DP), a component of more than 65,536
  cells (`u16` cells) or a state of more than 128 bits panic too. Any character other than `#`,
  `@` and `S` counts as floor, and an input without regions gives `Some(1)` (the empty product);
  the reference returns `None` for both;
- **two robots in one compartment:** part two panics; part one answers the assignment, ignoring
  that the robots could block each other, where the reference returns `None` (the reason this
  model was not taken as the reference);
- the farthest-robot bound instead of the pair tables, the dense array, FxHash, `u128` and the
  deduplication are the Rust-specific choices the reference left out.

## Tests

The examples, random tree mazes (both parts against the naive twins, solvable and unsolvable
broadcasts), shared compartments, several shelters or none, `\r\n`, robotless and ragged regions,
malformed input. `best::tests` add the panics, identical mazes and a brute-force check of the
assignment DP with up to three robots per maze.

## Benchmark

`cargo bench --bench day10 -- --quick` (arm64 laptop, release, real input; load average about
4–6 during both runs, so rough numbers):

| Function | Before (own algorithm) | Reference |
|---|---|---|
| `parse` | 5.5 µs | 3.8 µs |
| `part_one_naive` | 22.3 µs (BFS + DP) | 459 µs (BFS with `HashMap`) |
| `part_one` | 16.7 µs | 36.0 µs |
| `part_two` | 11.9 ms | 21.6 ms |
| `part_two_naive` (example) | 1.48 ms | 7.2 ms (`Vec` keys) |
| `part_two` (example) | 91 µs | 120 µs |

The "Before" `part_one` and `part_two` rows are the code now in `best::`; a later `--quick` run
next to the reference (load average about 5–7) gave the same picture: best about 2× faster in
part one and about 1.6× in part two.

Part two of the reference is slower mainly because the dense array for small states and the fast
hasher are gone (the earlier notes measured the array alone at about −35 %); the pair tables cost
a little to build but save expansions. Part one builds full move tables per compartment, which
only part two needs, to share one model between the parts.

## History

| Version | `part_two` (real input) | Note |
|---|---|---|
| BFS over joint states | about 63 s | first version, exponential |
| IDA*, farthest-robot bound, `Vec` keys | 0.78 s | submitted |
| IDA* with `u128` keys | 0.18 s | slow on a long path; cannot detect "no solution" |
| A*, bucket queue, `FxHashMap` | 19.2 ms | |
| A* + dense array for states up to 22 bits | 12 ms | now `best::part_two_best` |
| reference: A* + pair tables + std `HashMap` | 21.6 ms | |

Part one went from a bitmask DP assignment (22 µs) to a per-component split (17 µs, now
`best::part_one_best`). Rejected: a dense mixed-radix BFS (won only on a small state space with a
long path) and `u64` keys with `FxHasher` (its weak `finish` clustered the keys; the std hasher
has no such problem).

## Open questions

- Robots sharing a compartment would need a search over the real positions with collisions;
  every port leaves that case unsupported.
