# Day 11: Sprawling Warehouse (Rattle)

Solution: [`day11/src/main.rt`](../day11/src/main.rt) · other languages:
[Rust](../../rust/docs/day11.md), [Ruby](../../ruby/docs/day11.md), [Go](../../go/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a one-register machine. Each line either adds a constant to the
accumulator (`acc = acc + X`) or replaces it by a constant minus itself (`acc = X - acc`), and may
carry a guard `if acc < Y` or `if acc > Y` (strict) that skips the line when false. Part one: the
accumulator after running the program once from 2026. Part two: how many integer start values
(negative ones included) end on 2026.

Edge cases: an empty program is the identity (part one gives 2026, part two counts 1). A line that
does not match the grammar: `Error::Input`. In part one a value beyond `i64`, in part two a window
bound (2026 plus the sum of every `|X|`), a moved boundary or a guard's `Y + 1` beyond `i64`:
`Error::Unsupported`.

## The Rattle solution

**Part one** runs the program with `checked_add` / `checked_sub`.

**Part two** works forwards (the Go port's design): instead of following start values, it follows
*how many* start values reach each accumulator value.

- Every line changes `|acc|` by at most `|X|`, so only start values with
  `|start| <= bound = 2026 + Σ|X|` can reach 2026; the answer is finite.
- The count of start values reaching each value is a step function, kept as an **unsorted list of
  deltas** `(at, count)`: from `at` upwards, `count` more start values reach each value, so the
  count at `v` is the sum of the deltas at `<= v`. It starts as `+1` at `-bound` and `-1` at
  `bound + 1`; the counts always sum to 0.
- Each line moves the deltas on the side of its guard where it runs (the guard is the proved
  `machine::holds`): an addition moves a delta to `at + X`; the mirror image `X - acc` turns the
  step between `at - 1` and `at` into the opposite step between `X - at` and `X - at + 1`, so
  `(X - at + 1, -count)`.
- A guard cuts the step function at its boundary `cut` (`Y` for `<`, `Y + 1` for `>`): with `K` the
  count just below `cut` (the sum of the deltas below it, taken before any moves), the lower side
  gets `(cut, -K)` and the upper side `(cut, +K)`, and the one on the running side moves with the
  line. Nothing is sorted or merged; the list grows by at most two deltas per line.
- The answer is the sum of the deltas at `<= 2026`. Every position, `K` and the sum are checked
  (`checked_add`/`checked_sub`); `-K` cannot overflow, as `K` counts start values.

O(n·m) for n lines and m ≤ 2 + 2n deltas. Tests check it against brute force over the window: on
the example and on 200 pseudo-random short programs whose constants and guards lie near 2026.

**Changed for the same-algorithm benchmark** ([`docs/algorithms.md`](../../docs/algorithms.md)):
part two used to go backwards, pulling {2026} through the program from the last line to the first
as a union of integer intervals, sorted and merged after every line (with a limit of a million
intervals). Its cost grows with the number of preimage intervals, which is large on the real
input (see the Rust notes); the forward deltas' cost does not, and they are the reference every
port implements. The window replaces the unbounded intervals; its price is that an input whose
window bound overflows `i64` is now `Error::Unsupported`. Part one and its proof are unchanged.

| Version (`scripts/local.sh 11`, load 4.1–4.9) | Run time |
|---|---|
| backward intervals | 24–26 ms (four runs) |
| forward deltas | 19–20 ms in two runs, 31 and 33 ms in two others |

Whole-process times on the real input (the Rattle compiler without proofs, x86-64 Docker under
Rosetta, other sessions running); a day that does almost nothing takes about
20 ms there.

**Best variant:** best = reference, no `best.rt`. Backward intervals took 3.4 ms per call for part
two against 82 µs for the forward deltas (warm `--bench`, unproved build without `-O3` under
Rosetta, 2026-12-19, load about 3.5); part one did not change.

## Proved correct (part one)

Part one's machine is plain Rattle with contracts, in [`day11/src/machine.rt`](../day11/src/machine.rt)
(the instruction types, `holds`, `apply` and `run`); parsing and part two stay in the Rust
dialect, which builds and reads those types.

- [`specs/Lib.antt`](../day11/specs/Lib.antt) gives the machine's meaning on integers without
  bounds (`ℤ`): a guard holds by `<`/`>`, a line adds or subtracts, and `run` applies the lines in
  order, skipping those whose guard is false.
- `holds` returns exactly the spec's guard; every value that `apply` or `run` returns is the
  spec's value. They may return `None` when an `i64` would overflow (`checked_add`/`checked_sub`,
  whose contracts are in Rattle's `core`), so part one never prints a wrapped number; that they
  return `None` *only* on overflow is not proved.
- The proof is one loop invariant (running the rest of the program from the current accumulator
  gives what the whole program gives from the start); the default tactic does the rest.
- Checked against itself: comparing the wrong way in `if acc < Y`, or computing `acc - X` for
  `acc = X - acc`, makes the build fail.

How much this adds: here the spec is the puzzle's own definition of the machine, and the code is
close to it, so the proof mostly rules out arithmetic slips and overflow, not a wrong algorithm.
(Day 2 is the stronger case, where the spec walks waypoint by waypoint and the code uses a
formula.) Part two, the clever part (the forward deltas), has no contract, though it decides
each guard with the proved `holds`.

## Rattle notes

- Only `Vec`, a small `Copy` struct, `iter_mut`, `checked_*` and one `as` cast from `i64` to `u64`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the backward-interval version got a
  verdict, so Rattle proved it safe (no undefined behaviour) and part one correct as above. The
  forward version (`machine.rt`, its spec and proofs unchanged) builds with the Rattle compiler
  without proofs (`scripts/local.sh`), its tests pass there and both answers match
  `data/answers.txt`; the proved build (`scripts/check.sh`, 2026-12-19) gives a verdict, its tests pass under `rattle_test`, and every answer matches.
- Run time on the real input with the backward-interval version: 8 ms for the whole process, one
  run on a 32-vCPU x86-64 cloud VM; provisional, not a benchmark.
