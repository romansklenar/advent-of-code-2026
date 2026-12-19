# Day 2: Fulminating Farmland (Rattle)

Solution: [`day02/src/main.rt`](../day02/src/main.rt) · other languages:
[Rust](../../rust/docs/day02.md), [Ruby](../../ruby/docs/day02.md), [Go](../../go/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Waypoints lie in a line in a repeating cycle of six colours (`r o y g b v`), and a robot starts on a
red one. The input is a program of colour letters; each instruction sends the robot to the next
waypoint of that colour ahead, so a move is 1 to 6 waypoints long (6 for its own colour). Part one:
the total distance of the program as written. Part two: the same letters reordered greedily, each
move taking the remaining colour that gives the longest move; the total distance of that order.
ASCII whitespace (space, tab, line feed, form feed, carriage return) is ignored, also inside the
program; any other character, other Unicode spaces included, is malformed input (`Error::Input`).
This is the contract chosen for every port ([`docs/algorithms.md`](../../docs/algorithms.md)); the
Rattle port used to ignore every Unicode space (`char::is_whitespace`). An empty program
travels 0 in both parts: a distance is a sum over the moves, and a sum over nothing is 0.

## The Rattle solution

Colours are indices 0..6, and the move from colour `a` to `b` is `(b + 6 - a) % 6`, with 0 meaning
6. Part one sums the moves along the program.

Part two needs no simulation; it has a closed form (as in the Rust, Ruby and Go ports). Each
distance belongs to exactly one colour, so the greedy choice has no ties. The robot starts on red
and first uses up the red instructions, 6 each. After that the longest move is always to the
nearest colour behind it that is still left (5 is the farthest a different colour can be), and it
uses that colour up too. Colours ahead of it are already used up, so it visits the colours present
in the order r, v, b, g, y, o and never wraps. Every instruction costs 6 except the jumps between
colours: a jump `k` colours back costs `6 - k`, and the jumps go back `6 - c` colours in all, where
`c` is the first colour after red (o = 1, …, v = 5) in the program. So the answer is `6n - (6 - c)`,
or `6n` when the program is only red (or empty). A test checks the formula against the greedy
simulation, kept under `#[cfg(test)]`, on every program of up to six instructions. Both parts are
O(n) for a program of n letters. `6n` is bounded by the input's length, so part two needs no
overflow check.

**Best variant:** best = reference, no `best.rt`. The reference changed only the whitespace
contract (`is_whitespace` before). Separate builds put the old part two ahead (2.4 µs against
3.8 µs), but in one binary that holds both, the reference took 2.2–3.3 µs and the old parse
2.6 µs, depending on where it sits in the program: code layout, not the solution (warm `dayNN --bench` on the real input, the Rattle compiler at `-O3` without proofs in x86-64 Docker under Rosetta, old and new builds alternating, 2026-12-19, load 3.0–3.7; a proxy, not the proved builds on the VM).

## Proved correct (part one)

Part one's core is plain Rattle with contracts, in [`day02/src/travel.rt`](../day02/src/travel.rt);
parsing and part two stay in the Rust dialect, which calls it.

- **The spec models the puzzle literally**, not the code's trick:
  [`specs/Lib.antt`](../day02/specs/Lib.antt) puts waypoint `p` (0, 1, 2, …) at colour `p % 6`
  with the robot on waypoint 0; an instruction steps forward one waypoint at a time until the
  colour matches (`next_of`), and part one's answer is where the robot ends (`travel`).
- **The spec is checked against the puzzle's own examples**: four programs from the statement
  evaluate to the distances it gives (`example-*`, proved by computation). So a wrong spec would
  fail the build too.
- **The code uses arithmetic instead**: `(to % 6 + 6 − from % 6) % 6`, with 0 meaning 6. Its
  contract says that from any waypoint `p` of colour `from`, stepping forward reaches the next
  `to` exactly at `p + distance`; `total` returns `Some (travel program)` for any program of at
  most 2^40 instructions (`None` beyond, where the sum might not fit a `u64`). Both are `#[total]`.
- **The bridge** is two lemmas in [`proofs/Lib.antt`](../day02/proofs/Lib.antt): six steps of the
  walk land where the arithmetic says, and on the colour looked for. The loop invariant in
  [`proofs/Invariants.antt`](../day02/proofs/Invariants.antt) says that `sum` is the robot's
  waypoint and `at` its colour, and bounds `sum` (each instruction ahead moves at most 6). One
  loop step is answered by hand; the default tactic does the rest.
- **Checked against itself**: a wrong distance for equal colours, or a loop that forgets to move
  the current colour, makes the build fail.

So the verdict now says more than "safe": part one's answer is where a robot that walks waypoint
by waypoint ends, for the parsed program. Parsing is not proved (the dialect's iterators and
`char` methods have no contracts), and part two has no contract.

## Rattle notes

- Only arrays, `Vec`, `chars`, `matches!` over the five ASCII whitespace characters, `position`,
  `find` and `map_or`; no collections.
- The colour lookup is `iter().position` over a `&[u8]` byte-string constant (`b"roygbv"`),
  comparing with `colour as char`.
- `Error::NoAnswer` is never built (an empty program travels 0) and carries `#[allow(dead_code)]`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour), the Rust-dialect part with no contract and no proof by
  hand, and part one correct as above; the binary that runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
  The ASCII-only parser (a change in the dialect code only; `travel.rt`, its spec and proofs are
  unchanged) builds without proofs (`scripts/local.sh`), its tests pass with the Rattle compiler
  and both answers match; the proved build (`scripts/check.sh`, 2026-12-19) gives a verdict, its tests pass under `rattle_test`, and every answer matches.
- Run time on the real input: 1 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM;
  provisional, not a benchmark.
