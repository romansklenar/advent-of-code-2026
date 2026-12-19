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

Edge cases: an unknown room name, a missing room `T`, a repeated room or a diagram of the wrong
size: `Error::Input`. No path across: `Error::NoAnswer`. Inputs that break the property below:
`Error::Unsupported`.

## The Rattle solution

Call a mundane tile a block of level 0, and an n × n grid of level-(k−1) blocks a block of level k;
the final map is a level-9 block of room `T`. The map is far too large to search, so the solution
describes each block by a 4 × 4 matrix of distances between the middle ports of its four sides
(level 0: BFS inside the tile from each door). This is exact only if every block behaves like a
tile, so it is checked:

- Level 0: each side's only opening is its middle cell (n odd).
- Level k: in the graph of the child blocks' ports (child matrices as edges inside a child, cost 1
  between facing ports of neighbours), a union-find shows which border ports of the block connect.
  Every border port except the four middles must connect to no other border port.

If that holds, any other border port only leads into a pocket that touches one port on each side
of a block boundary and nothing else, so paths across the map only ever enter and leave blocks
through middle ports, and the leftmost/rightmost cells other than the middle ones lead nowhere. The
block's matrix then comes from Dijkstra (`BinaryHeap`) from its four middle ports over the 4n² port
nodes. Only room types that occur at a level are computed (found top-down from `T`). The answer is
the left-to-right entry of `T`'s matrix at level 9, accumulated with `checked_add` in `u64`.

The example and our input both satisfy the property. Cost: per level and room type four Dijkstra
runs on 4n² nodes; about 30 ms in total with `rustc -O`. The tests also check the unexpanded
example map (the 25 × 25 one from the puzzle) and a hand-built straight corridor.

## Rattle notes

- Uses `HashMap<char, usize>`, `BinaryHeap<Reverse<(u64, usize)>>`, `VecDeque`, fixed arrays
  `[[u64; 4]; 4]` copied by value, a closure that captures the union-find `parent` mutably, and
  `str::starts_with` / `ends_with`.
- `INF` is `u64::MAX` and is matched as a constant pattern in `fewest_steps`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and its answer matches `data/answers.txt`.
- Run time on the real input: 30 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM
  (n2-standard-32); provisional, not a benchmark.
