# Day 12: Unfathomable Workshop (Rattle)

Solution: [`day12/src/main.rt`](../day12/src/main.rt) · other languages:
[Rust](../../rust/docs/day12.md), [Ruby](../../ruby/docs/day12.md), [Go](../../go/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input lists room types, each with two n × n diagrams: a grid of room names (the recursive
form) and a grid of walls and floor (the mundane form, with one opening on each side). The workshop
starts as room `T`'s grid of names; eight times, every name is replaced by that room's grid; finally
every name becomes its mundane tile. Part one: the fewest steps (four directions) from any floor
cell in the leftmost column to any floor cell in the rightmost column of that map, n¹⁰ cells wide.
Day 12 has only part one.

Edge cases: no rooms at all: nothing to measure (`Error::NoAnswer`). An unknown room name, a
missing room `T`, a repeated room, an unknown tile character, or a room that is not two n × n
diagrams with n odd (the same n for every room): `Error::Input`. No path across:
`Error::NoAnswer`. Inputs that break the property below: `Error::Unsupported`.

## The Rattle solution

Call a single cell of a mundane tile a block of level 0, and an n × n grid of level-(k−1) blocks a
block of level k; a tile is a level-1 block, and the final map is a level-10 block of room `T`.
Every block has a port on each side, numbered as nodes `cell * 4 + side` inside its parent. The
map is far too large to search, so the solution describes each block by a 4 × 4 matrix of
distances between the middle ports of its four sides. A floor cell's four ports are 0 apart and a
wall cell's are unreachable, so a tile is computed by the same function as every level above it,
`block_matrix`. This is exact only if every block behaves like a room, so it is checked for every
block that is built:

- In the graph of the child blocks' ports (child matrices as edges inside a child, cost 1 between
  facing ports of neighbours), a union-find shows which border ports of the block connect. Per
  union-find root it counts the border ports and notes whether one is off a side's middle; a root
  with two or more border ports, one of them off the middle, is refused.

If that holds, any other border port only leads into a pocket that touches one port on each side
of a block boundary and nothing else, so paths across the map only ever enter and leave blocks
through middle ports, and the leftmost/rightmost cells other than the middle ones lead nowhere. At
level 1 this allows a walled middle door (its distances are unreachable) and a dead-end opening
off the middle; a floor corner on the border, or an opening off the middle that reaches another
border opening, is refused. The block's matrix then comes from Dijkstra (`BinaryHeap`) from three of its middle
ports over the 4n² port nodes (distances are symmetric), with the neighbours of a node worked out
on the fly: the other three ports of its child and the facing port of the neighbour. Only room types
that occur at a level are computed (found top-down from `T`). The answer is the left-to-right
entry of `T`'s matrix at level 10, accumulated with `checked_add` in `u64` (distances grow with
n to the power of the level, so they are not bounded by the input length).

Room names are resolved to indices once in `parse`, and tiles are stored as indices into the two
level-0 blocks (wall, floor), so a tile is the plan of a level-1 block as it stands.

| Build (Rosetta on an Apple M4 Pro, whole process, median of 3) | Run time |
|---|---|
| before: BFS per tile, a port graph (`adj`) built per block, an O(B²) border check | 51 ms |
| after: cells as 4-port blocks, neighbours on the fly, a count per union-find root | 50 ms |

Measured with `scripts/local.sh 12` (the Rattle compiler without proofs, x86-64 Docker under
Rosetta), old and new builds alternating, on 2026-12-19 at a load average of 4.3–4.6 (other
sessions were running, so not a quiet machine). That is no measurable change: the rewrite is for
readability. A trivial day takes about 21 ms there (process start-up under Rosetta), and the
native `rustc -O` build takes 10–20 ms before and after. The example and our input
both satisfy the property. The tests also check the unexpanded example map (the 25 × 25 one from
the puzzle), a hand-built straight corridor and single tiles (a walled door, a dead-end opening,
an off-centre door).

## Rattle notes

- Uses `HashMap<char, usize>` (only in `parse`), `BinaryHeap<Reverse<(u64, usize)>>`, a type
  alias for the fixed array `[[u64; 4]; 4]` (copied by value, and a `const` array of two of them),
  a closure that returns a reference into a slice, `match` guards, `Iterator::zip`,
  `ok_or_else` and `str::starts_with` / `ends_with`.
- `INF` is `u64::MAX` and is matched as a constant pattern in `fewest_steps`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`), measured before this rewrite: the
  program gets a verdict, so Rattle proves it safe (no undefined behaviour) with no contract and no
  proof by hand, and the binary that runs is the verdict's. Its tests pass under `rattle_test`, and
  its answer matches `data/answers.txt`. The rewritten program has been built only without proofs
  (`scripts/local.sh`) so far.
- Run time on the real input before this rewrite: 30 ms for the whole process, one run on a
  32-vCPU x86-64 cloud VM; provisional, not a benchmark.
