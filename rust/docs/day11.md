# Day 11: Sprawling Warehouse

Solution: [`src/bin/11.rs`](../src/bin/11.rs) · benchmark: [`benches/day11.rs`](../benches/day11.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A program for a one-register machine: each instruction is `acc = acc + X` or `acc = X - acc`,
optionally guarded by `if acc < Y` or `if acc > Y` (it runs only when the guard holds). Part one
runs the program once from 2026; part two counts every integer the program maps to 2026. The
example gives 3545 and 40 (`data/examples/11.txt`); our answers are in `data/answers.txt`.

**Why part two is finite:** a guard splits the integers into two half-lines, and on each of them an
instruction is one-to-one (a shift or a mirror image). So every value has at most two preimages per
instruction, at most 2^n for the whole program, and only inputs with
`|x| <= |2026| + Σ|X|` can reach 2026 at all (each instruction changes `|acc|` by at most `|X|`).

## Reference algorithm (since 2026-12-19)

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), so the
cross-language benchmark compares the same algorithm:

- **Part one:** direct simulation in checked `i64`.
- **Part two: forward boundary deltas** (the Go port's scheme). Instead of the set of inputs, track
  *how many* inputs reach each accumulator value, as an unsorted list of steps ("from value `at`
  upwards, `count` more"). It starts with every input in `-bound..=bound` reached once (two
  steps). An instruction moves the steps on the side of its guard where it runs: a shift moves
  them by `X`, the mirror `X - acc` turns a step between `at - 1` and `at` into the opposite step
  between `X - at` and `X - at + 1`. A guard also cuts the count at its boundary: the inputs that
  reach the value just below it are added as one step on each side. The list grows by at most two
  per guard and is never sorted or merged; at the end the answer is the sum of the steps at or
  below 2026. O(n²) in the worst case, independent of how many preimage intervals there are.

**Contract** (as in the Go port): one instruction per line, words separated by any whitespace;
blank lines are skipped; an empty program is the identity. Anything else is malformed. Numbers are
`i64` without the two values at each end of the range (so `Y + 1` and the bound need no special
case). Any overflow gives `None` instead of a panic; the old parser panicked on malformed input.
Answers are now `i64` (they were `i128`).

**Naive twin** (`part_two_naive`, the test oracle): walk the program backwards from `{2026}`,
keeping the inputs that reach it as sorted, merged intervals (sort after every instruction), now in
checked `i64` too. Part one has no naive twin: the simulation is already the straightforward
version.

## What was removed and why

- The previous `part_two` was the same backward interval walk with a linear merge instead of a sort
  (`inputs_for_merge`); its cost grows with the number of intervals, which is why the reference is
  the forward scheme.
- The exponential forward piece split (`pieces`, `count_preimages`, `part_two_forward`), kept only
  as a test oracle on small programs; a brute force over the bound now plays that role in the tests.
- `i128` everywhere: checked `i64` is the shared rule.

## Measurements

Criterion `--quick`, real input. The removed version was measured before the change (load
average about 6.6), the naive and the reference one after it while other agents were busy (load
average 13–46), so compare the naive and reference rows with each other and the rest only roughly:

| Version | `part_one` | `part_two` |
|---|---|---|
| naive (backward intervals with sort) | | 3.03 ms |
| removed: backward intervals with merge, `i128` | 10.8 µs | 1.02 ms |
| **reference** | **21 µs** | **39 µs** |

History in short: a hand-written byte parser (about 2 µs for part one) was removed on 2026-12-13
in favour of plain `str` parsing; the merge instead of a sort made the backward walk about 4×
faster than its sorting version.

## Tests

`cargo test --bin 11`: the examples (part two also against a brute force over a window), small
programs whose preimages lie on either side of a guard, 1000 random programs on which the reference
must match a brute force over `-bound..=bound` (and stay within 2^n), 300 on which it must match the
naive twin, malformed lines (unknown operators, `acc - 5`, `5 + acc`, numbers at the end of the
range) and overflow (`None`).
