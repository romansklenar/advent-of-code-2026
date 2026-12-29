# Day 5: Rhythmic Factory (Ruby)

Solution: [`lib/advent_of_code/day05.rb`](../lib/advent_of_code/day05.rb) · tests:
[`test/day05_test.rb`](../test/day05_test.rb) · benchmark: [`bench/day05.rb`](../bench/day05.rb) · other
languages: [Rust](../../rust/docs/day05.md), [Go](../../go/docs/day05.md),
[Swift](../../swift/docs/day05.md), [Kotlin](../../kotlin/docs/day05.md),
[Python](../../python/docs/day05.md), [Elixir](../../elixir/docs/day05.md),
[Elm](../../elm/docs/day05.md), [Rattle](../../rattle/docs/day05.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A microwave display starts at 0. The input is a row of buttons in square brackets: append the
digits A at the end (`[A]`, a display showing zero is overwritten), multiply (`[*A]`), integer
division (`[/A]`), replace every occurrence of A with B in the decimal notation (`[A->B]`), rewrite
the number in octal read as a decimal number (`[oct]`) and delete the last digit (`[bksp]`).

- Part 1: the sum of all **distinct** numbers that can be reached with at most three presses.
- Part 2: any number of presses, but the display has only four digits. A button after which the
  number would be larger than 9,999 does nothing. The sum of all reachable numbers.

Contract (shared with the other ports since 2026-12-19): the input is whitespace-separated
tokens, each `[label]`; anything else (text between buttons, `[]`, an unknown label) and `[/0]`
raise `ArgumentError`. `[A->B]` replaces left to right without overlaps (`gsub`), for any length
of A and B. The display limit is by value, so a replacement result like "0000" is 0. Ruby computes
exactly: where the other ports report a 64-bit overflow in part one, CRuby gives the exact sum
with Bignums (user decision, 2026-12-19).

## Algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)): both parts ask
"which numbers can the display reach from 0?", so one breadth-first search serves both,
`reachable(buttons, presses:, limit:)`. Only numbers new in the last round are pressed again;
part one stops after three rounds, part two when a round brings nothing new. A press beyond the
limit leaves the display as it was. The set of seen numbers is a `Hash` in part one (unbounded)
and an array of 10,000 flags in part two.

Complexity: part 1 O(P · H · T), part 2 O(V · T · c), with P = 3 presses, H values reachable in
part 1, T buttons, V ≤ 10,000 values and c ≤ 4 digits for the string round trips of `[A->B]` and
`[oct]`. Memory O(V).

## Best variant

`part_one_best` / `part_two_best`: the same search and parser, but a one-digit `[A->B]` replaces
digit by digit, arithmetically, without strings (`Best::Button#replace_digit`, the code from before
the shared reference). Measured 2026-12-19, our own warm loop (median per call) under CRuby + YJIT,
best and reference alternating in one process on the real input, load average 3.8–4.9, so
provisional: part 1 0.012 → 0.011 ms (within noise), part 2 3.6 → 2.0 ms (1.8×).

## Naive version

`part_one_naive` tries every sequence of up to three presses (`repeated_permutation`),
`part_two_naive` searches level by level with `product`; both work on the labels and the display
as text (`press_label`). They share only the tokenizer with the reference (and call `buttons` once
to reject the same input), so the random test really checks one against the other.

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | 2.09 ms | 30.8 µs | 27.4 µs |
| 2 | 63.37 ms | 7.15 ms | 3.66 ms |

Against the naive version the reference is 68× and 8.9× faster, the best variant 76× and 17×.

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, YJIT, benchmark-ips, real input, 2026-12-09, load average ~5–6, so preliminary. These
predate the shared reference; with `gsub` for every replacement part 2 takes about 4.3 ms (part 1
0.020 ms, our own warm loop, load average 3.4–4.2).

| Version | Part 1 | Part 2 |
|---|---|---|
| naive (labels, text, no pruning / BFS via `product`) | 818 µs | 29.1 ms |
| 2026-12-09 (two searches, `replace_digit`) | 14.2 µs | 1.76 ms |

Part 2 step by step: naive 29.1 ms → `Struct` + `case`, an array of flags, `tr` for `[A->B]`
2.92 ms → `replace_digit` arithmetically 1.77 ms. Variants of the 2.92 ms step:

| Variant | Time | |
|---|---|---|
| array of flags (kept) | 2.92 ms | |
| `Hash` as a set | 3.64 ms | 1.24× slower |
| `Set` (`add?`) | 3.69 ms | 1.26× slower |
| level-by-level BFS with `flat_map` + `select` + `Set` | 4.62 ms | 1.58× slower |
| `gsub` instead of `tr` for single-digit patterns | 4.00 ms | 1.37× slower |
| polymorphic buttons (a `Struct` class per kind) | 3.34 ms | 1.14× slower: a megamorphic `press` call site YJIT cannot specialise |

Part 1 (search only, parsing ~4.7 µs on top): naive 818 µs; levels with `product` 13.7 µs; with
`flat_map` 8.9 µs; with `each` loops and a `Hash` (the shared `reachable`) 6.8 µs. Pruning does most
of the gain; `product` allocates an array per value × button pair.

Rejected:
- **`[oct]` arithmetically:** ~4 % on part 2 (1.72 vs. 1.79 ms); `to_s(8).to_i` says what the
  puzzle means.
- **Inner loop over buttons** (one button per `press` call site): ~4 %, within the noise.
- **One search per part** (until 2026-12-12): merged for readability. Drafts with `flat_map` +
  `uniq - seen` (2.0× slower in part 2), a `Set`/`Hash` with `each` (1.4×) and
  `each_with_object` (1.3×) were too slow; plain `each` loops over flags came within 5–7 % of the
  old DFS, since YJIT compiles them together with their blocks.
- **Arithmetic `replace_digit` in the reference:** the other ports have one general replacement,
  so the reference uses `gsub` (about 2× slower in part 2); the arithmetic version lives on as the
  best variant.

## Tests

`test/day05_test.rb`, every version of each part: the puzzle examples, every press the puzzle
mentions (via `Button#press` and the naive `press_label`), replacements without overlaps, the
display limit, numbers beyond 64 bits (exact in part one, 0 in part two), malformed input, and 150
random button sets (`Random.new(2026)`) where every version must agree with the naive one.

## Spinel

Compiles without changes and gives CRuby's answers (2026-12-09; again on the current code in the
2026-12-19 run of [`../../docs/benchmarks.md`](../../docs/benchmarks.md), which checks the answers).
Part 1 is unbounded: three long `[A]` or `[*A]` presses exceed 2⁶³, where Spinel raises on the Int64
overflow and CRuby goes on with Bignums. In part 2 only a press *before* the limit check could
overflow, with a huge `[*A]`.
