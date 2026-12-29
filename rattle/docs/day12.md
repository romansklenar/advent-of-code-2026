# Day 12: Unfathomable Workshop (Rattle)

Solution: [`day12/src/main.rt`](../day12/src/main.rt) · other languages:
[Rust](../../rust/docs/day12.md), [Go](../../go/docs/day12.md), [Swift](../../swift/docs/day12.md),
[Kotlin](../../kotlin/docs/day12.md), [Python](../../python/docs/day12.md),
[Elixir](../../elixir/docs/day12.md), [Elm](../../elm/docs/day12.md),
[Ruby](../../ruby/docs/day12.md)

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

The reference algorithm of [`docs/algorithms.md`](../../docs/algorithms.md). Call a single cell of
a mundane tile a block of level 0, and an n × n grid of level-(k−1) blocks a block of level k; a
tile is a level-1 block, and the final map is a level-10 block of room `T`. The map is far too large
to search, so each block is described by a 4 × 4 matrix of distances between the middle ports of
its four sides, computed from its children's matrices. A floor cell's four ports are 0 apart and a
wall cell's are unreachable, so tiles and every level above them go through the same function,
`block_matrix`.

This is exact only if every block behaves like a room: no border port off a side's middle may
connect to another border port. A union-find over the children's ports checks that for every block
built and refuses the input otherwise (`Error::Unsupported`). Where it holds, paths across the map
enter and leave blocks only through middle ports; at level 1 this still allows a walled middle door
and a dead-end opening off the middle. The matrix then comes from Dijkstra (`BinaryHeap`) from
three middle ports (distances are symmetric) over the 4n² port nodes, with neighbours worked out on
the fly. Only room types that occur at a level are computed (found top-down from `T`). Distances
grow with n to the power of the level, so they are `u64` with `checked_add`.

The example and our input both satisfy the property. Besides the example, the tests check the
unexpanded example map, a hand-built straight corridor and single tiles (a walled door, a dead-end
opening, an off-centre door).

**Best variant:** best = reference, no `best.rt`. Rejected: a BFS per tile, a port graph built per
block and an O(B²) border check; the rewrite was no faster, but reads better. Run times:
[`docs/benchmarks.md`](../../docs/benchmarks.md).

## Rattle notes

- Uses `HashMap<char, usize>` (only in `parse`), `BinaryHeap<Reverse<(u64, usize)>>`, a type
  alias for the fixed array `[[u64; 4]; 4]` (copied by value, and a `const` array of two of them),
  a closure that returns a reference into a slice, `match` guards, `Iterator::zip`,
  `ok_or_else` and `str::strip_prefix` / `strip_suffix`.
- `INF` is `u64::MAX` and is matched as a constant pattern in `fewest_steps`.
- The proved build (`scripts/check.sh`, compiler `3237c14`, `o3 = True`) gives a verdict with no
  contract and no proof by hand; the tests pass under `rattle_test` and the answer matches
  `data/answers.txt`.
