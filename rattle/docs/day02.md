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
Whitespace is ignored; any other character is malformed input (`Error::Input`). An empty program
travels 0 in part one and has no reordering in part two (`Error::NoAnswer`).

## The Rattle solution

Colours are indices 0..6, and the move from colour `a` to `b` is `(b + 6 - a) % 6`, with 0 meaning
6. Part one sums the moves along the program. Part two keeps a count per colour and, at each step,
tries distances 6, 5, …, 1 and takes the first colour `(at + d) % 6` that is still left. Each
distance belongs to exactly one colour, so the greedy choice has no ties. Both parts are O(n) for a
program of n letters (part two does at most six checks per step). Sums use `checked_add`.

## Proved correct (part one)

Part one's core is plain Rattle with contracts, in [`day02/src/travel.rt`](../day02/src/travel.rt);
parsing and part two stay in the Rust dialect, which calls it.

- [`specs/Lib.antt`](../day02/specs/Lib.antt) states the rule as the puzzle does: `distance from to`
  is how many waypoints ahead the next one of colour `to` is (6 for the same colour), and
  `travel at program` is the sum of the moves of a program that starts at colour `at`.
- `distance` meets `result ≡ specs.distance from to`, and `total` meets
  `result ≡ Some (specs.travel 0 program)` for any program of at most 2^40 instructions (and
  `None` beyond, where the sum might not fit a `u64`). Both are `#[total]`: no panic, they end.
- The proof is a loop invariant in [`proofs/Invariants.antt`](../day02/proofs/Invariants.antt)
  (what is summed plus what is ahead is the whole distance; each instruction ahead adds at most 6,
  which rules out overflow) and one lemma, `distance ≤ 6`. The default tactic does the rest.
- Checked against itself: a wrong distance for equal colours, or a loop that forgets to move the
  current colour, makes the build fail.

So the verdict now says more than "safe": part one's answer is the spec's value for the parsed
program. Parsing is not proved (the dialect's iterators and `char` methods have no contracts).

## Rattle notes

- Only arrays, `Vec`, `chars`, `is_whitespace` and `checked_add`; no collections.
- The colour lookup scans a `&[u8]` byte-string constant (`b"roygbv"`) and compares with
  `colour as char`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 1 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM
  (n2-standard-32); provisional, not a benchmark.
