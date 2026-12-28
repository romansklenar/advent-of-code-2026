# Day 12: Unfathomable Workshop

Solution: [`src/bin/12.rs`](../src/bin/12.rs) · benchmark: [`benches/day12.rs`](../benches/day12.rs) ·
other languages: [Go](../../go/docs/day12.md), [Swift](../../swift/docs/day12.md),
[Kotlin](../../kotlin/docs/day12.md), [Python](../../python/docs/day12.md),
[Elixir](../../elixir/docs/day12.md), [Elm](../../elm/docs/day12.md),
[Ruby](../../ruby/docs/day12.md), [Rattle](../../rattle/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

The last day has only one puzzle; the second star is a button that appears once all other stars are
done. Answer: the accepted value is in the gitignored `data/answers.txt`.

## Task

A schematic describes rooms, each with a one-character name and two n × n diagrams (n odd):

- **recursive:** a grid of room names;
- **mundane:** a grid of walls (`#`) and floor (`.`), with a door in the middle of each side.

The workshop is room `T`'s recursive diagram, expanded eight times (every name replaced by that
room's recursive diagram), then every name replaced by its mundane diagram. We want the fewest
steps (up, down, left, right) from any floor cell of the left column to any floor cell of the
right column. The example gives 40 steps without expansion and 19,472,200 after eight. The final
map of the real input is astronomically large, so it cannot be built.

## Reference algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), the Go/Rattle model:

- A **block of level 0** is one cell of a mundane diagram; a **block of level L** is an n × n grid
  of level L − 1 blocks (the workshop is room `T` at level 10). Each block is described by a
  4 × 4 `Matrix` of shortest distances between the doors in the middle of its sides (`INF`:
  unreachable).
- `block_matrix` builds a block's matrix from its children's by Dijkstra over the children's
  doors, from three middle doors (the matrix is symmetric).
- Four middle doors describe a block only if no border door off a side's middle connects to another border door;
  a union-find (`has_side_door`) checks every block that is built, otherwise the input is refused.
- Only the rooms that occur at each level under `T` are computed.

Complexity: for L levels, R rooms needed per level and an n × n diagram, about
L · R · 3 · n² log n² for the Dijkstra runs.

**Contract** (as Rattle; the error kinds are an internal `Error`, `part_one` returns `None` for
every one): no rooms or no path → no answer; text before the first room, an unknown or repeated
room name, no room `T`, diagrams that are not n × n with one odd n for all → malformed; a block
passable through a side door, or a distance beyond `u64` → unsupported. Blank lines, surrounding
whitespace and `\r\n` are ignored. A layout is refused only when an opening off the middle
actually makes a block passable, as in every port.

## Best variant (`best::part_one_best`)

The earlier solution (notes: `git show 90e72ff:rust/docs/day12.md`). It describes every block by
**port summaries** (`Summary`): the open cells on its border that a path can use (any number per
side) and the shortest distances between them. A mundane diagram is summarised by BFS
(`mundane_summary`), a template by Dijkstra over its children's ports (`compose`); ports that lead
nowhere are pruned (`prune`). Every room is summarised on every level.

Where it differs from the reference:

- more general: openings anywhere on a border are fine (the reference refuses a block passable
  through a side door), and mundane diagrams may have another size than the recursive ones;
- the mundane diagram is the lowest level, summarised by BFS, instead of cells as level-0 blocks;
- input contract: malformed input (no rooms, an unknown room, diagrams of mixed sizes, a missing
  diagram) panics instead of returning `None`;
- it is fast only while pruning keeps few ports per side, as on the example and our input (a
  test checks at most one per side on the example).

## Naive twin (test oracle)

`solve_naive(input, expansions)` builds the whole map and walks it by BFS from every floor cell of
the left column. It only runs for small sizes (one expansion of the real input already takes about
170 ms), so it is compared with `solve(input, expansions)` on small numbers of expansions. It solves
every layout, including those the reference refuses.

## Tests

The example (also against the naive walk for 0–2 expansions), hand-checked matrices, the contract
(side doors, no way across, malformed input, whitespace) and 300 random schematics against the
naive walk, most of them built so the reference must solve them, the rest exercising the refusal.
`best::tests` add the one-port-per-side property and random schematics with openings anywhere on
the border.

## Benchmark

`cargo bench --bench day12 -- --quick`, release, real input, the machine busy with other builds
(load average about 4.5–6.5), so only the rough ratio counts:

| Function | Before (port summaries) | After (reference) |
|---|---|---|
| `day12_full/part_one` (8 expansions) | 8.2 ms | 14.3 ms |
| `day12/solve_one_expansion` | 2.3 ms | 3.4 ms |
| `day12/naive_one_expansion` | 147 ms | 171 ms |

The "Before" `part_one` and `solve_one_expansion` rows are the code now in `best::`; a later
`--quick` run next to the reference (load average about 5–7) gave the same picture: best about
1.6× faster for the full answer and 1.4× for one expansion (`day12/best_solve_one_expansion`).

The reference is slower here: level 1 runs Dijkstra over the cells of a mundane diagram instead of
a BFS, every Dijkstra allocates its distance vector and runs to the end, and the adjacency is read
from the child matrices on every pop. That is the price of the same algorithm in every port.

## History (short)

The port summaries were the first solution: 12.5 ms, then 9.7 ms with CSR adjacency, then 7.7 ms
by using the symmetry of the distances (now `best::part_one_best`). Rejected then: computing only
the rooms `T` needs (about 10 %, now part of the reference), reusing the graph topology across
levels, packing the heap entries, and stopping Dijkstra early (no measurable effect). The answer
was checked independently with a Python prototype and by brute force on small expansions.
