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

## Best variant (`best::part_one_best`, `best::part_two_best`)

For the "best per language" benchmark `pub mod best` after the reference code in `src/bin/11.rs` holds the
fastest Rust version of each part:

- **Part one** is the earlier version, restored from commit `90e72ff` (`git show
  90e72ff:rust/src/bin/11.rs`, its notes in `git show 90e72ff:rust/docs/day11.md`): the same
  simulation, but its parser cuts each line with `strip_prefix` / `split_once` on the fixed words
  instead of collecting the words into a `Vec`, and it computes in unchecked `i128`. That is about
  2× faster than the reference (rough `--quick` runs, load average about 5–7).
- **Part two: best = reference.** The earlier backward interval walk with a linear merge
  (`inputs_for_merge`) is far slower than the forward boundary deltas, so `part_two_best` only
  calls `part_two` and is not benchmarked a second time.

Where part one differs from the reference:

- input contract: exactly the spacing of the puzzle (`acc = acc + X`, ` if acc < Y`); anything
  else (other spacing, unknown operators, `acc - 5`, `5 + acc`, a leading `+`) panics instead of
  returning `None`;
- returns `i128`, the reference `i64`; the benchmark compares them after conversion;
- one deliberate change to the old code: numbers must fit an `i64` (before, any `i128`), so the
  `i128` accumulator cannot overflow; the reference also refuses the two values at each end of
  the `i64` range, which the best variant accepts.

Its tests (`best::tests`) cover the example and the statement's worked examples, the parser
panics and 1000 generated programs on which it must match the reference, from 2026 and from
every start value in −100..=100. Not restored: the old `part_two`, the exponential piece split
(`pieces`, `part_two_forward`), which only served as a test oracle.

## Measurements

Criterion `--quick`, real input. The old version was measured before the change (load
average about 6.6), the naive and the reference one after it while other agents were busy (load
average 13–46), so compare the naive and reference rows with each other and the rest only roughly:

| Version | `part_one` | `part_two` |
|---|---|---|
| naive (backward intervals with sort) | | 3.03 ms |
| old (`90e72ff`), `i128`; its part one is now `best::part_one_best` | 10.8 µs | 1.02 ms (backward intervals with merge) |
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
