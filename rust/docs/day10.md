# Day 10: Icy Expanse

Solution: [`src/bin/10.rs`](../src/bin/10.rs) · benchmark: [`benches/day10.rs`](../benches/day10.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

> **Rewritten on 2026-12-19 to the shared reference algorithm** ([`../../docs/algorithms.md`](../../docs/algorithms.md)),
> so that the cross-language benchmark compares languages on the same algorithm. The earlier
> versions are summarised under [History](#history).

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

**Compartments** (`compartments`): one flood fill (BFS) from each robot numbers the cells it can
reach in BFS order, so the robot starts on local cell 0. It records the move table
`next[cell][direction]`, which local cells are shelters, and the distance to the nearest shelter.
A second robot met during the fill makes the region unsupported. O(cells) per region.

**Part one** (`single_moves`): robots in separate compartments never meet, so the fewest single
commands are the sum of each robot's distance to its nearest shelter.

**Part two** (`broadcast_moves`): A* over the joint positions.

- The joint state packs each robot's local cell into a bit field of its own, just wide enough
  for its compartment, in one `u64` (`Layout`; more than 64 bits is unsupported). Plain shifts and
  masks, allowed for this day by the reference decision. Every robot starts on cell 0, so the
  start state is 0.
- The heuristic (`Heuristic`) is the maximum of exact sub-problem distances: every robot alone,
  and every pair of robots whose compartment sizes multiply to at most 4096. Each table comes
  from a backward BFS from all sheltered positions (`pair_distances`; a robot alone is paired
  with a one-cell, always-sheltered compartment). Each term is a lower bound that one broadcast
  changes by at most one, so the maximum is consistent, and it is 0 only when all robots are
  sheltered. A position from which some term can never finish is pruned.
- The queue is one stack (LIFO) per `f = g + h`, as `f` is a small integer; the cheapest known
  cost per state lives in a std `HashMap<u64, u32>`. With a consistent heuristic the first goal
  popped is optimal, and the search ends with `None` on an unsolvable region (finitely many
  states).

**Naive twins (test oracles):** `part_one_naive` runs a plain grid BFS from every robot with a
`HashMap` of distances and takes the nearest shelter; `part_two_naive` is a breadth-first search
over the joint grid positions with each state a `Vec<usize>` in a `HashSet`. Both check the
one-robot-per-compartment rule on their own. The naive part two is exponential and runs only on
small inputs (the example and the tests).

## Best variant (`best::part_one_best`, `best::part_two_best`)

For the "best per language" benchmark the earlier optimised version lives on in `pub mod best`
after the reference code in `src/bin/10.rs`, restored from commit `90e72ff` (`git show
90e72ff:rust/src/bin/10.rs`, its notes in `git show 90e72ff:rust/docs/day10.md`). Only the naive
versions and the IDA* (`part_two_ida`) were left out.

- **Part one:** one BFS per robot into a reused distance buffer (reset only where it was
  written), then a bitmask DP that assigns robots to distinct shelters, split by maze component.
- **Part two:** A* with a bucket queue and the farthest-robot heuristic (the largest distance of
  any robot to its nearest shelter, from a reverse BFS over the move table). Robots with identical
  mazes are tracked once, the joint state is a `u128`, and the table of the fewest moves per state
  is a dense array up to 22 bits of state, otherwise an `FxHashMap`.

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

The code is the old one unchanged. Its tests (`best::tests`) cover the examples, `\r\n`, a
robotless region, the panics, identical mazes, the nearer of two shelters and a robot without
one; 200 generated inputs (one robot per maze) on which both parts must agree with today's naive
twins, and 300 with up to three robots per maze on which part one must match a brute-force
assignment.

## Tests

- `test_part_one`, `test_part_two`: the example per region and in total, reference and naive.
- `test_reference_matches_naive_on_random_mazes`: 300 random inputs of 1–3 regions, each made of
  1–4 random tree mazes side by side with at most one robot and up to two shelters per maze. Both
  parts must agree with their naive twins, including on `None` (some broadcast regions never line
  up); the test checks that both solvable and unsolvable inputs occur.
- `test_shared_compartment_is_unsupported`: `None` in all four functions.
- `test_several_shelters_and_none`: the nearer shelter counts; a robot without one gives `None`.
- `test_crlf_robotless_and_ragged_regions`: `\r\n`, a robotless region (product 0), a ragged
  region without a border.
- `test_malformed_input`: an empty input, blank lines only, an unknown character.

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

The `part_one` and `part_two` rows of the "Before" column are the code now in `best::`. A later
`--quick` run of the restored `best::` functions next to the reference (load average
about 5–7) gave the same picture: best about 2× faster in part one and about 1.6× in part two.

Part two of the reference is slower mainly because the dense array for small states and the fast hasher are gone
(the earlier notes measured the array alone at about −35 %); the pair tables cost a little to
build but save expansions. Part one now builds full move tables per compartment, which only part
two needs, to share one model between the parts.

## History

| Version | `part_two` (real input) | Note |
|---|---|---|
| BFS over joint states | about 63 s | first version, exponential |
| IDA*, farthest-robot bound, `Vec` keys | 0.78 s | submitted |
| IDA* with `u128` keys | 0.18 s | slow on a long path; cannot detect "no solution" |
| A*, bucket queue, `FxHashMap` | 19.2 ms | |
| A* + dense array for states up to 22 bits | 12 ms | final own version, now `best::part_two_best` |
| reference: A* + pair tables + std `HashMap` | 21.6 ms | since 2026-12-19 |

Part one went from a bitmask DP assignment (22 µs) to a per-component split (17 µs, now
`best::part_one_best`) before the reference replaced it. Rejected along the way: a dense mixed-radix BFS (won only on a small state
space with a long path) and `u64` keys with `FxHasher` (its weak `finish` clustered the keys; the
std hasher has no such problem).

A bug found by the generated tests earlier: cells were once numbered in grid order while the
search assumed the robot sits on local cell 0. The BFS numbering keeps that true by construction.

## Open questions

- Robots sharing a compartment would need a search over the real positions with collisions;
  every port leaves that case unsupported.
