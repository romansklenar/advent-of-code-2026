# Day 5: Rhythmic Factory

Solution: [`src/bin/05.rs`](../src/bin/05.rs) · benchmark: [`benches/day05.rs`](../benches/day05.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A microwave display starts at `0`; the input is a row of buttons:

- `[A]` appends the digits of A (a displayed `0` is replaced; leading zeros in A count when
  appending to a non-zero value);
- `[*A]` multiplies, `[/A]` divides rounding down;
- `[A->B]` replaces every occurrence of the digits A by B in the decimal form (`0` has the digit 0);
- `[oct]` rewrites the number in octal and reads it back as decimal (123 → 173);
- `[bksp]` drops the last digit.

Part one sums the distinct values reachable in at most three presses; part two sums every value a
**four-digit** display can reach with any number of presses (a press past 9999 does nothing). The
example gives 4268 and 35 332 647 (`data/examples/05.txt`); our answers are in
`data/answers.txt`.

## Reference algorithm (since 2026-12-19)

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), with one arithmetic
`press` for both parts (digit vectors for `[A->B]` and `[oct]`, checked `u64` arithmetic otherwise):

- **Part one:** three BFS levels with the default `HashSet<u64>`, then a checked sum.
- **Part two:** BFS over the display values with a `Vec<bool>` of 10 000 and a `VecDeque`. The
  puzzle bounds the domain to 0 … 9999, so a dense array is allowed here.

**Contract** (the Rattle port's rules, decided for all ports): a multi-digit `[A->B]` replaces left
to right without overlaps (`1111` with `[11->2]` is `22`). `[/0]`, an unknown token and anything
that is not a digit run where one is expected are malformed. A number in a button beyond `u64` is
unsupported, and so is, in part one, a press or a sum beyond `u64`. All of these give `None`. In
part two a press beyond `u64` is beyond the display, so it does nothing. Before, the Rust port
saturated huge numbers, dropped `[/0]` and ignored overflowing presses in part one.

**Naive twins** (test oracles): the presses on decimal strings (`format!`, `str::replace`,
`str::parse`, which fails exactly when the result does not fit a `u64`), with whole-set levels in
a `HashSet` (part one) and a `HashSet` iterated until nothing is new (part two).

## Best variant (`best::part_one_best`, `best::part_two_best`)

For the "best per language" benchmark the earlier optimised version lives on in `pub mod best`
after the reference code in `src/bin/05.rs`, restored from commit `90e72ff` (`git show
90e72ff:rust/src/bin/05.rs`, its notes in `git show 90e72ff:rust/docs/day05.md`). Buttons are
preparsed into arithmetic ops (a single-digit `[A->B]` gets a `% 10` fast path, `[oct]` works on
3 bits at a time); part one is the same BFS with seen values below 4096 in a bitmap and larger
ones in an `FxHashSet`, summing each value when first seen; part two searches depth-first with
one bit per display value. Where it differs from the reference:

- contract (the old Rust one): a number in a button beyond `u64` is accepted (`[*A]` is dropped,
  `[/A]` becomes `[*0]`, a 20+-digit `[A]` only changes a displayed 0), `[/0]` is dropped as a
  no-op, and in part one a press beyond `u64` does nothing instead of giving `None` (only a sum
  beyond `u64` is `None`);
- the bitmap for an unbounded domain and FxHash are not allowed in the reference;
- the old `u128` string-based naive version was dropped (today's naive twin is the oracle), and
  so were the benchmark variants comparing seen-sets. Otherwise only doc comments changed.

Its tests (`best::tests`) are the old ones without the old naive: the examples, the statement's
edge cases, numbers beyond `u64`, the digit and octal helpers against `str::replace` and
`format!`, the bitmap + Fx set, part-two limits and edge cases; plus every op against today's
`press_naive`, 300 random button sets on which part two must equal the naive twin (part one too
whenever the naive twin has an answer), and bounded searches with other limits against a plain
search with the reference's `press`.

## Measurements

Criterion `--quick`, real input. The best variant was measured before the change (load
average about 6.6), the naive and the reference one after it while other agents were busy (load
average 13–46), so compare the naive and reference rows with each other and the rest only roughly:

| Version | `part_one` | `part_two` |
|---|---|---|
| naive (string presses) | 9.1 µs | 15.1 ms |
| best: preparsed ops, bitmap + Fx set, DFS (`best::`) | 0.59 µs | 201 µs |
| **reference** | **4.9 µs** | **989 µs** |

A rough `--quick` run after the restore (2026-12-19, load average about 5–7, other agents busy)
kept the order: the best variant about 6× faster than the reference in part one and 2× in part
two.

History in short: preparsed arithmetic ops and the bitmap made part one about 11× faster than the
`u128` string version; in part two the bitmap search was about 3.6× faster than a SipHash set and
about 10× faster than the naive string search.

## Tests

`cargo test --bin 05`: the examples, the statement's single presses (plus multi-digit
replacements), every button of a pool against the string version on thousands of values, 300 random
button sets on which both parts must match the naive twins, malformed and unsupported inputs, and
part-two edge cases (no-op buttons, every digit, the four-digit limit).
