# Day 10: Icy Expanse (Rattle)

Solution: [`day10/src/main.rt`](../day10/src/main.rt) · other languages:
[Rust](../../rust/docs/day10.md), [Ruby](../../ruby/docs/day10.md), [Go](../../go/docs/day10.md)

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

The parser pads each region with a wall border and keeps it as one byte vector, so a step from an
open cell never leaves it. One BFS flood fill per robot numbers the cells it can reach (its start
is local cell 0), with their distances, the cell each of the four moves leads to and the reverse
moves; both parts work on these numbers only.

The flood fills also reject a compartment that holds a second robot, for both parts.

**Part one.** With a compartment each, the robots never meet, so the fewest moves are the sum of
each robot's distance to its nearest shelter: the first shelter its BFS reaches. A robot whose
compartment has no shelter means no answer.

**Changed for the same-algorithm benchmark** ([`docs/algorithms.md`](../../docs/algorithms.md)):
part one used to build a cost matrix from the BFS distances to every shelter and solve it with the
Hungarian algorithm (O(r² s) for r robots and s shelters), so that robots sharing an area got an
answer too. That answer rested on an unproved argument (that the assignment's lower bound is
always reached), and part two refused those inputs anyway. The reference is the Go and Ruby
ports' model: nearest shelter per robot, a shared compartment unsupported in both parts. The
assignment, its 2000-robot limit and about 110 lines went; the run time is part two's.

**Part two.** Each robot is a small automaton over the cells of its compartment (four moves, a
blocked move stays put). The region needs the shortest word that brings every automaton to a
shelter at once: a shortest path in the product of the automata. A plain BFS over joint positions
is hopeless for a region with a dozen robots (the reachable set passes millions of states), so the
solution runs A*:

- The heuristic is the maximum of exact sub-problem distances: every robot alone, and every pair
  of robots whose compartment sizes multiply to at most 4096. Each table comes from a backwards
  BFS from the sheltered positions over the reverse moves; a robot alone is paired with a one-cell
  compartment that is always a shelter, so one function builds both kinds. One move changes each
  term by at most one, so the maximum is consistent and a state is final when popped; with every
  robot's own term in it, it is 0 only when all robots are sheltered.
- Joint states are packed into a `u64` (a bit field per robot; every robot starts on local cell
  0, so the start state is 0). The open list is a bucket queue indexed by f = g + h whose entries
  carry g, so a pop needs no heuristic: an entry is stale when its g is no longer the best, and
  the goal when f = g. The best g of each state reached lives in a `HashMap<u64, u32>`.

Before this rewrite the heuristic used every pair of robots, and the largest region's single pair
table (two big compartments) had over a million entries; building it cost more than the search.
Like the Go port (`go/docs/day10.md`), the pair tables are now limited to 4096 entries and the
single-robot terms cover the rest.

| Build (Rosetta, whole process, median of 3) | Run time |
|---|---|
| before: every pair table, `HashMap` for the best g | 79 ms |
| after: single-robot terms + pairs ≤ 4096, `HashMap` for the best g | 44 ms |
| rejected: the same with an array for states of ≤ 22 bits | 37 ms |

Measured with `scripts/local.sh 10` (the Rattle compiler without proofs, x86-64 Docker under
Rosetta), old and new builds alternating, on 2026-12-19 at a load average of 4.3–4.6 (other
sessions were running, so not a quiet machine). A trivial day takes about 21 ms there, so more
than half of what is left is process start-up under Rosetta. The rejected array saved about
8 ms for some 30 lines (a second store and its own test); readability comes first in this
port, so the map stayed (2026-12-19, load 3.8–4.5, three runs each). On the VM the proved O3
build took 74 ms before the rewrite, 27 ms with the array and 23 ms with the map (one run each),
so natively the map costs nothing.

Limits (`Error::Unsupported`): robots sharing a compartment (both parts), a joint state wider than
64 bits, more than 50 million joint states, a product beyond `u64`.

| Version (`scripts/local.sh 10`, load 4.1–4.9) | Run time |
|---|---|
| Hungarian assignment in part one | 46 ms (four runs) |
| nearest shelter per robot | 43–48 ms (three of four runs; one outlier of 115 ms) |

**Best variant:** best = reference, no `best.rt`. Part one ties (Hungarian 178–190 µs, nearest
shelter 179–201 µs). Part two's search did not change (its robot loop only moved into
`robots`); separate builds put the old one ahead (16.0–16.7 ms against 18.7–19.8 ms), but with
both in one binary they took the same time (16.7–17.3 ms and 16.8–17.0 ms), so the gap was code
layout (warm `dayNN --bench` on the real input, the Rattle compiler at `-O3` without proofs in x86-64 Docker under Rosetta, old and new builds alternating, 2026-12-19, load 3.0–3.7; a proxy, not the proved builds on the VM).

## Rattle notes

- Uses `HashMap`, fixed-size arrays of `Vec` (`[Vec<Vec<u32>>; 4]`) and of `u32` (`[u32; 4]`),
  closures that capture locals (`pack`, `estimate`), `Option::copied`, `ok_or`, `ok_or_else`,
  `Iterator::position` and `format!` with inline arguments. The arrays of
  vectors are built element by element rather than with `[expr; 4]`, which needs `Copy`.
- The product uses `checked_mul`; part one's sum of BFS distances is bounded by the number of cells.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the version with the Hungarian
  assignment got a verdict (`scripts/check.sh`, 2026-12-19), so Rattle proved it safe (no undefined
  behaviour) with no contract and no proof by hand. The current version builds with the Rattle
  compiler without proofs (`scripts/local.sh`), its tests pass there and both answers match
  `data/answers.txt`; the proved build (`scripts/check.sh`, 2026-12-19) gives a verdict, its tests pass under `rattle_test`, and every answer matches.
- Run time on the real input: 23 ms for the whole process (before the review against the
  other ports: 74 ms), one run each on a 32-vCPU x86-64 cloud VM; provisional, not a
  benchmark.
