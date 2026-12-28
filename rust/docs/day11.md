# Day 11: Sprawling Warehouse

Solution: [`src/bin/11.rs`](../src/bin/11.rs) · benchmark: [`benches/day11.rs`](../benches/day11.rs) ·
other languages: [Go](../../go/docs/day11.md), [Swift](../../swift/docs/day11.md),
[Kotlin](../../kotlin/docs/day11.md), [Python](../../python/docs/day11.md),
[Elixir](../../elixir/docs/day11.md), [Elm](../../elm/docs/day11.md),
[Ruby](../../ruby/docs/day11.md), [Rattle](../../rattle/docs/day11.md)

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

## Reference algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)):

- **Part one:** direct simulation in checked `i64`.
- **Part two: forward boundary deltas** (the Go port's scheme). Instead of the set of inputs, track
  *how many* inputs reach each accumulator value, as an unsorted list of steps (`Delta`), starting
  with every input in `-bound..=bound`. An instruction moves (shift) or mirrors the steps on the
  side of its guard where it runs, and the guard's boundary adds at most two steps. The answer is
  the sum of the steps at or below 2026. O(n²) in the worst case, independent of how many
  preimage intervals there are.

**Contract** (as in the Go port): one instruction per line, words separated by any whitespace;
blank lines are skipped; an empty program is the identity. Anything else is malformed. Numbers are
`i64` without the two values at each end of the range (so `Y + 1` and the bound need no special
case). Any overflow gives `None` instead of a panic.

**Naive twin** (`part_two_naive`, the test oracle): walk the program backwards from `{2026}`,
keeping the inputs that reach it as sorted, merged intervals (sort after every instruction), in
checked `i64`. Part one has no naive twin: the simulation is already the straightforward version.

## Best variant (`best::part_one_best`, `best::part_two_best`)

- **Part one** is the earlier version (notes: `git show 90e72ff:rust/docs/day11.md`): the same
  simulation, but its parser cuts each line with `strip_prefix` / `split_once` on the fixed words
  instead of collecting the words into a `Vec`, and it computes in unchecked `i128`. About 2×
  faster than the reference (rough `--quick` runs, load average about 5–7).
- **Part two: best = reference.** The earlier backward interval walk with a linear merge is far
  slower than the forward boundary deltas, so `part_two_best` only calls `part_two` and is not
  benchmarked a second time.

Where part one differs from the reference:

- input contract: the puzzle's single spaces inside a line (`acc = acc + X`, ` if acc < Y`;
  lines are trimmed and blank ones skipped); anything else (other spacing, unknown operators,
  `acc - 5`, `5 + acc`, a leading `+`) panics instead of returning `None`;
- returns `i128`, the reference `i64`; the benchmark compares them after conversion;
- numbers must fit an `i64`, so the `i128` accumulator cannot overflow; unlike the reference it
  accepts the two values at each end of the `i64` range.

## Measurements

Criterion `--quick`, real input. The old version was measured before the change (load
average about 6.6), the naive and the reference one after it while other agents were busy (load
average 13–46), so compare the naive and reference rows with each other and the rest only roughly:

| Version | `part_one` | `part_two` |
|---|---|---|
| naive (backward intervals with sort) | | 3.03 ms |
| old (`90e72ff`), `i128`; its part one is now `best::part_one_best` | 10.8 µs | 1.02 ms (backward intervals with merge) |
| **reference** | **21 µs** | **39 µs** |

Rejected along the way: a hand-written byte parser (about 2 µs for part one), dropped in favour
of plain `str` parsing; the merge instead of a sort made the backward walk about 4× faster.

## Tests

`cargo test --bin 11`: the examples (part two also against a brute force over a window), small
guarded programs, 1000 random programs against a brute force over `-bound..=bound` (and within
2^n), 300 against the naive twin, malformed lines and overflow (`None`). `best::tests`: the
examples, the parser panics, and 1000 random programs against the reference from many start values.
