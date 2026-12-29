# Day 10: Icy Expanse (Rattle)

Solution: [`day10/src/main.rt`](../day10/src/main.rt) · other languages:
[Rust](../../rust/docs/day10.md), [Go](../../go/docs/day10.md), [Swift](../../swift/docs/day10.md),
[Kotlin](../../kotlin/docs/day10.md), [Python](../../python/docs/day10.md),
[Elixir](../../elixir/docs/day10.md), [Elm](../../elm/docs/day10.md),
[Ruby](../../ruby/docs/day10.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is several grid regions separated by blank lines: walls `#`, paths `.`, robots `@` (on a
path) and shelters `S`. Every robot must end on a shelter of its own. The answer of each part is the
product, over the regions, of the fewest moves per region.

- Part one: one robot moves one step per instruction.
- Part two: an instruction is broadcast to every robot of the region; each robot that can step that
  way does so, the others stay. The robots must all be on shelters at the same moment; a robot on a
  shelter keeps obeying instructions.

Edge cases: no regions, or a robot that cannot reach a shelter: no answer (`Error::NoAnswer`). A
region without robots takes no moves (its factor is 0). Another character: `Error::Input`.
Outside the diagram counts as wall, so rows may differ in length. Robots that share a connected
area are refused in **both** parts (`Error::Unsupported`): the puzzle does not say what happens
when two broadcast robots meet, and part one then needs a general assignment that no port proves
right. In the examples and in our input every robot has a walled compartment of its own with one
shelter.

## The Rattle solution

The reference algorithm of [`docs/algorithms.md`](../../docs/algorithms.md). Each region is padded
with a wall border, so a step from an open cell never leaves it. One BFS flood fill per robot
numbers the cells it can reach, with their distances and the cell each move leads to (and back);
both parts work on these numbers only. The flood fills also refuse a compartment that holds a
second robot, for both parts.

**Part one.** With a compartment each, robots never meet, so the fewest moves are the sum of each
robot's distance to its nearest shelter, the first one its BFS reaches.

**Part two.** Each robot is a small automaton over its compartment (a blocked move stays put); the
region needs the shortest word that brings every automaton to a shelter at once, a shortest path in
the product of the automata. A plain BFS over joint positions is hopeless for a dozen robots, so
the solution runs A*:

- The heuristic is the maximum of exact sub-problem distances: every robot alone, and every pair of
  robots whose compartment sizes multiply to at most 4096 (`PAIR_LIMIT`; a larger table costs more
  than the search it saves). Each table comes from a backwards BFS from the sheltered positions; a
  robot alone is paired with an always-sheltered one-cell compartment, so one function builds both.
  One move lowers each term by at most one, so the maximum is consistent, and it is 0 only when
  every robot is sheltered.
- Joint states are packed into a `u64`, one bit field per robot. The open list is a bucket queue
  indexed by f = g + h whose entries carry g, so a pop needs no heuristic; the best g of each state
  lives in a `HashMap<u64, u32>`.

Limits (`Error::Unsupported`): robots sharing a compartment (both parts), a joint state wider than
64 bits, more than 50 million joint states, a product beyond `u64`.

**Best variant:** best = reference, no `best.rt`. Rejected attempts:

- A Hungarian assignment over the distances to every shelter in part one, so that robots sharing an
  area got an answer too: it rested on an unproved argument, part two refused those inputs anyway,
  and it was no faster.
- Pair tables for every pair of robots: the largest region's table had over a million entries and
  cost more than the search.
- An array instead of the map for joint states of at most 22 bits: some 30 more lines, faster under
  Rosetta but slower in the proved O3 build on the VM, so the map stayed.

Run times: [`docs/benchmarks.md`](../../docs/benchmarks.md).

## Rattle notes

- Uses `HashMap`, fixed-size arrays of `Vec` (`[Vec<Vec<u32>>; 4]`) and of `u32` (`[u32; 4]`),
  closures that capture locals (`pack`, `estimate`), `Option::copied`, `ok_or`, `ok_or_else`,
  `Iterator::position` and `format!` with inline arguments. The arrays of vectors are built element
  by element rather than with `[expr; 4]`, which needs `Copy`.
- The product uses `checked_mul`; part one's sum of BFS distances is bounded by the number of cells.
- The proved build (`scripts/check.sh`, compiler `3237c14`, `o3 = True`) gives a verdict with no
  contract and no proof by hand; the tests pass under `rattle_test` and both answers match
  `data/answers.txt`.
