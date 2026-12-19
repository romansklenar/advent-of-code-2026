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

Edge cases: no regions, more robots than shelters, or a robot that cannot reach a shelter: no
answer (`Error::NoAnswer`). Another character, or a region without robots: `Error::Input`. Outside
the diagram counts as wall. In part two, robots that share a connected area are refused
(`Error::Unsupported`): the puzzle does not say what happens when two broadcast robots meet. In the
examples and in our input every robot has a walled compartment of its own with one shelter.

## The Rattle solution

**Part one.** BFS distances from every robot (robots do not block each other's BFS) give a cost
matrix; the Hungarian algorithm (with potentials, O(r² s) for r robots and s shelters) finds the
cheapest assignment. Robots are interchangeable, so this lower bound can always be met by moving
them in a suitable order (a robot in another's way takes over its shelter); with one robot per
compartment it is simply the sum of the distances.

**Part two.** Each robot is a small automaton over the cells of its compartment (four moves, a
blocked move stays put). The region needs the shortest word that brings every automaton to a
shelter at once: a shortest path in the product of the automata. A plain BFS over joint positions
is hopeless for a region with a dozen robots (the reachable set passes millions of states), so the
solution runs A*:

- The heuristic is the maximum, over every pair of robots, of the exact broadcast distance of that
  pair alone, read from a table that a backwards BFS fills from all "both sheltered" pairs (the
  predecessor lists of each automaton give the reverse moves). A max of exact sub-problem distances
  is consistent, so a state is final when it is popped.
- Joint states are packed into a `u64` (a few bits per robot), the open list is a bucket queue
  indexed by f = g + h, and a `HashMap<u64, u32>` keeps the best g.

On our input the search touches only a few hundred to a few thousand joint states per region; the
pair tables of the largest region (two big compartments) dominate. About 30 ms user time for both
parts with `rustc -O`.

Limits (`Error::Unsupported`): robots sharing a compartment in part two, a joint state wider than
64 bits, a pair table over 20 million entries, more than 50 million joint states, more than 2000
robots in a region for part one, a product beyond `u64`.

## Rattle notes

- Uses `HashMap`, `HashSet`, `VecDeque`, fixed-size arrays of `Vec` (`[Vec<u32>; 4]`), closures
  that capture locals (`unpack`, `heuristic`, the cost accessor in `assignment`), `Option::copied`
  and `format!` with inline arguments. The arrays of vectors are built element by element rather
  than with `[expr; 4]`, which needs `Copy`.
- `i64` arithmetic in the Hungarian algorithm is bounded by the sum of all finite costs; the
  product uses `checked_mul`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 74 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM
  (n2-standard-32); provisional, not a benchmark.
