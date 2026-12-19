# Day 5: Rhythmic Factory (Ruby)

Solution: [`lib/advent_of_code/day05.rb`](../lib/advent_of_code/day05.rb) ·
tests: [`test/day05_test.rb`](../test/day05_test.rb) · benchmark: [`bench/day05.rb`](../bench/day05.rb) ·
Rust version: [`rust/docs/day05.md`](../../rust/docs/day05.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A microwave display starts at 0. The input is a row of buttons in square brackets: append the
digits A at the end (`[A]`, a display showing zero is overwritten), multiply (`[*A]`), integer
division (`[/A]`), replace every occurrence of A with B in the decimal notation (`[A->B]`), rewrite
the number in octal read as a decimal number (`[oct]`) and delete the last digit (`[bksp]`).

- Part 1: the sum of all **distinct** numbers that can be reached with at most three presses.
- Part 2: any number of presses, but the display has only four digits. A button after which the
  number would be larger than 9,999 does nothing. The sum of all reachable numbers.

We take the display limit by numeric value (> 9,999), so a replacement result like "0000" is simply
0. The puzzle does not cover division by zero; since 2026-12-19 `[/0]` is malformed input
(`ArgumentError`, both versions), as is an unknown button (`[+1]`, `[*]`, …).

## Shared reference algorithm (2026-12-19)

`part_one` / `part_two` are the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)):
three breadth-first rounds with a Hash for part one, a breadth-first search over a flag array of
10 000 (the display bounds the domain) for part two, one `Button#press` for both. The contract
follows the Rattle port's rules:

- **Tokens:** the input is whitespace-separated tokens, each `[label]`; anything else (text
  between buttons, `[]`, `[3][4]`) raises `ArgumentError`. Before, a regular expression picked
  the bracketed labels out and ignored the rest.
- **`[/0]` is malformed** (`ArgumentError`); before, it was a button that did nothing.
- **`[A->B]`** replaces every occurrence of the digits A by B, left to right without overlaps
  (`gsub` on the decimal text), for every length of A and B. The arithmetic `replace_digit` fast
  path for single digits is gone: the other ports have one general replacement, and one way to
  press reads better. It costs part two about 2×.
- **No 64-bit bounds** (since 2026-12-19): where the other ports report an overflow as
  unsupported (a number in a label, the `shift` of `[A]`, a value reached in part one or part
  one's sum), Ruby computes the exact sum with Bignums. A short-lived `Int64.check` that refused
  those inputs was removed the same day (user decision). No real input comes near 64 bits. In
  part two a press beyond the display does nothing anyway.

Timing: our own warm loop under CRuby + YJIT, one process per run, before and after on the same day, load average 3.4–4.2 with other agents running, so provisional: part 1 0.014 → 0.020 ms, part 2 1.9 → 4.3 ms (`gsub` instead of the
arithmetic single-digit replacement).

## Best variant

`part_one_best` / `part_two_best` bring back the optimised code from before the shared reference: the
same breadth-first search (`reachable`, shared), but a one-digit `[A->B]` replaces digit by digit,
arithmetically, without strings (`Best::Button#replace_digit`); longer replacements still use `gsub`.
The buttons come from the reference's parser (`Best.buttons` converts them), so the token rules and
`[/0]` raise as in the reference. `Best::Button` is a copy of `Button` with the extra action, so the
reference's `Button` stays as it is; Spinel compiles the shared search over both.

Measured 2026-12-19: our own warm loop (median per call) under CRuby + YJIT, best and reference alternating in one process on the real input, load average 3.8–4.9 with other agents running, so provisional. Part 1 0.012 → 0.011 ms (within noise), part 2 3.6 → 2.0 ms (1.8×).

## The Ruby solution

*This section describes the current code; the old parsing and `[/0]` are described in the section above, `replace_digit` under the optimisations below.*

### Buttons

The parser (`buttons` → `labels` → `button`) splits the input on whitespace, requires each token
to be `[label]`, and turns each label into `Button = Struct.new(:action, :a, :b, :shift)`, where
`a` and `b` are the numbers from the label as in the puzzle (`[A->B]`), and `shift`, used only by
`[A]`, is 10 to the number of A's digits. `press(value)` is one `case` on the action:

| Button | `press` |
|---|---|
| `[A]` | `value * shift + A`, `shift = 10**digits(A)` computed in the parser (keeps leading zeros, `[05]` on 3 gives 305) |
| `[*A]` | `value * A` |
| `[/A]`, `[bksp]` | `value / A`, `[bksp]` is simply `[/10]` |
| `[A->B]` | `value.to_s.gsub(A, B).to_i` (left to right, without overlaps) |
| `[oct]` | `value.to_s(8).to_i` |

**A display showing zero** needs no special case for `[A]`: `0 * shift + A` is A. The same in
the naive version: `"0" + "3"` is `"03"`, i.e. 3.

### One search for both parts

Both parts are the same question, "which numbers can the display reach from 0?", with different
limits, so they share one level-by-level search (since 2026-12-12, see
[Readability review](#readability-review-2026-12-12)):

```ruby
def part_one(input) = reachable(buttons(input), presses: 3).sum
def part_two(input) = reachable(buttons(input), limit: DISPLAY_LIMIT).sum
```

`reachable(buttons, presses: nil, limit: nil)` keeps a `frontier`: the numbers that were new in
the previous round. Only those are pressed again (*pruning*): whatever can be reached from an
already seen number we reached earlier or equally early. It stops after `presses` rounds, or, with
`presses: nil`, when a round brings nothing new. One round (`press_each`) presses every button on
every number of the frontier:

```ruby
shown = button.press(value)
shown = value if limit && shown > limit # a result that would not fit: nothing happens
next if seen[shown]
```

The display rule of part 2 is that one line, written the way the puzzle says it: the press does
nothing, so the display keeps `value`, which has been seen already.

The set of seen numbers is an **array of flags** `Array.new(limit + 1, false)` when there is a
limit (at most 10,000 small integers, "seen?" is one array index), and a `Hash` without one (part 1
is unbounded). Both answer `seen[x]` and `seen[x] = true`, so the loop does not care which it has.

**Complexity:** part 1 O(P · H · T), part 2 O(V · T · c). P = 3 presses, H = values reachable
in part 1, T = buttons, V ≤ 10,000 reachable values, c ≤ 4 digits for the string round trips of
`[A->B]` and `[oct]`. Memory O(V).

### Naive version

Works directly with the labels and with the display text (`press_label`, a regex on every press):
- `part_one_naive`: all sequences of 0 to 3 presses via `repeated_permutation`, each folded with
  `inject` from zero, then `uniq.sum`;
- `part_two_naive`: level-by-level BFS via `product` while new values keep appearing; values above
  9,999 are discarded.

The naive and the optimised version share only the tokenizer (`labels`); the naive one also calls
`buttons` once so that it rejects the same malformed input. Each has its own label interpretation
and press, so the random test really checks them against each other.

## Optimisations and measurements

Ruby 4.0.10, YJIT, benchmark-ips, real input. **Preliminary numbers from 2026-12-09** (load
average ~5–6, other agents running). The final rows are from `rake 'bench[5]'`, the intermediate
steps and rejected variants from scripts outside the repository (same machine, same load). These
are the numbers before the shared reference; since 2026-12-19 part 2 takes about 4.3 ms (see
above).

| Version | Part 1 | Part 2 |
|---|---|---|
| naive (labels, text, no pruning / BFS via `product`) | 818 µs | 29.1 ms |
| optimised (2026-12-09, two searches, `replace_digit`) | 14.2 µs | 1.76 ms |
| speed-up | 57× | 16.5× |

### Part 2 step by step

| Step | Time | What changed |
|---|---|---|
| 0. naive | 29.1 ms | regex on every press, strings, level-by-level BFS with `Array#-` |
| 1. `Struct` + `case`, DFS, array of flags, `tr` for `[A->B]` | 2.92 ms | parsing once, a set without hashing |
| 2. `replace_digit` arithmetically (recursion; removed 2026-12-19) | 1.77 ms | no strings for single-digit `[A->B]` |

Variants of step 1 (everything else the same):

| Variant | Time | |
|---|---|---|
| array of flags (kept) | 2.92 ms | |
| `Hash` as a set | 3.64 ms | 1.24× slower |
| `Set` (`add?`) | 3.69 ms | 1.26× slower |
| level-by-level BFS with `flat_map` + `select` + `Set` | 4.62 ms | 1.58× slower, allocates an array per level |
| `gsub` instead of `tr` for single-digit patterns | 4.00 ms | 1.37× slower |
| polymorphic buttons (a `Struct` class for each kind, one `press`) | 3.34 ms | 1.14× slower |

Why:
- **The set as an array of flags.** There are at most 10,000 values and they are small integers, so
  "have I seen x?" is a single array index. `Hash` and `Set` have to hash and look up in a table.
- **One `Struct` with `case` instead of polymorphism.** Six classes with their own `press` look
  "more object-oriented", but the `button.press` call then sees six different classes (a megamorphic
  call site) and YJIT cannot specialise it. A `case` on a symbol is cheap for YJIT.

**`replace_digit` (removed 2026-12-19).** The `[A->B]` buttons cost more than half of part 2:
`to_s` and `gsub` allocate strings on every press. From 2026-12-09 single-digit patterns took an
arithmetic fast path, a recursion over the digits from the right
(`value == a ? b : value` for one digit, else recurse on `value / 10` and `value % 10`), chosen
once at parse time; it allocated nothing and made part 2 1.6× faster than `tr` (1.77 vs.
2.92 ms; it also beat a loop with `place *= 10`). The other ports have one general replacement,
so the shared reference went back to `gsub` for every pattern, about 2× slower in part 2.

Rejected:
- **`[oct]` arithmetically.** The recursive `octal(v) = v < 8 ? v : octal(v >> 3) * 10 + (v & 7)`
  speeds up the whole of part 2 by only ~4 % (1.72 vs. 1.79 ms; the loop version the same).
  `to_s(8).to_i` is a one-liner and says exactly what the puzzle wants. Its allocations (see the
  profile) are the price of readability.
- **Inner loop over buttons** (for each button walk the whole level, so that each `press` call
  site sees one button): 1.67 vs. 1.73 ms, ~4 %, within the noise under load.
- **Level-by-level BFS with an array of flags instead of DFS:** 1.81 vs. 1.77 ms, the same. DFS
  needs only one stack. (Rejected on 2026-12-09; since 2026-12-12 the level-by-level search is
  the final one, because part 1 needs the levels and one search now serves both parts.)

### Part 1

The "(script)" numbers measure only the search over already parsed buttons. `rake bench` measures
the whole `part_one` including parsing (~4.7 µs).

| Variant | Time |
|---|---|
| naive: every sequence via `repeated_permutation` | 818 µs |
| levels with `frontier.product(buttons).map` + `uniq - seen` | 19.2 µs (from `rake bench`), 13.7 µs (script) |
| levels with `flat_map` + `uniq - seen` (final until 2026-12-11) | 14.2 µs (from `rake bench`), 8.9 µs (script) |
| levels with `each` loops and a `Hash` as the set (**the shared `reachable` since 2026-12-12**) | 6.8 µs (script) |

- **Pruning** does most of the gain: over ten times fewer presses than the total length of all
  sequences, and no regex per press.
- **`flat_map` instead of `product`** (1.5×): `product` allocates a small array for every
  value × button pair, `flat_map` with a nested `map` does not.
- **Loops with a `Hash`** were rejected on 2026-12-09 (another 1.3×, ~2 µs, but longer); since
  2026-12-12 they are the shape of the shared search, because the loops keep part 2 fast and one
  search for both parts reads better than two short ones.
- Parsing takes ~4.7 µs, roughly a third of the time of part 1.

### Readability review (2026-12-12)

The user's rule since 2026-12-12: readability mostly outweighs speed. Day 5 had two searches,
`sum_reachable` (part 1: levels with `flat_map`, `uniq` and `Array#-`) and `sum_on_display`
(part 2: DFS with a stack and an array of flags), and the display rule lived only in the second
one. They are now one `reachable(buttons, presses:, limit:)` (the idea of passing both limits to
one search comes from an external solution), with the display rule in one place. `Button#b` no
longer has two meanings: for `[A]` it used to hold the power of ten, now that is `shift`, and `b`
is only ever the B of `[A->B]`.

The first unified drafts were too slow for part 2 (the condition was to stay within ~10–20 % of
the old DFS): `flat_map` + `uniq - seen` was 2.0× slower, a `Set` or `Hash` with `each` loops
1.4×, `each_with_object` with flags 1.3×. The final `pressed = []` + `each` loops with flags came
within 5–7 % (1.86–1.95 ms vs. 1.77–1.83 ms, load average 9–17). So the cost was the hashed set
and the blocks called from C (`flat_map`, `filter_map`, `each_with_object`); plain `each` loops
are compiled together with their blocks by YJIT. Before / after in one run (load ~31–34): part 1
14.3 → 12.2 µs, part 2 1.82 → 1.95 ms (+7 %).

## Tests

*Since 2026-12-19: `[/0]` and junk between buttons raise (`test_division_by_zero_is_malformed`, `test_rejects_unknown_buttons`), numbers beyond 64 bits give the exact sum (`test_numbers_beyond_64_bits_are_exact`); the single-digit test became `test_replacements_go_left_to_right_without_overlaps`.*

`bundle exec rake test TEST=test/day05_test.rb`. Every test runs for the naive and the optimised
version:

- puzzle examples: 4,268 and 35,332,647;
- every press mentioned in the puzzle (`[3]`, `[*11]`, `[/7]`, `[1->8]`, `[0->8]` on 0, `[oct]`,
  `[bksp]` down to 0) plus leading zeros (`[05]`), `[1->0]` on 10 and multi-digit patterns, always via
  `Button#press` and via the naive `press_label`;
- replacements left to right without overlaps (`[11->2]` on 111 gives 21, `[0->00]` on 101 gives
  1001), via `Button#press` and `press_label`;
- display limit: 4,096 → 8,192 → nothing; `[12345]` is wider than the display (part 2 gives 0,
  part 1 without a limit 12,345 + 1,234,512,345 + 123,451,234,512,345);
- `[/0]` raises; a label beyond 64 bits (`[2⁶³]`, 22 digits with leading zeros) gives part one's
  exact sum and part two 0, and the two versions agree on a sum beyond 64 bits; buttons that
  never leave zero, and empty input, give 0;
- all ten digits cover the whole display (the sum 0–9,999);
- buttons separated by newlines and by `\r\n`;
- unknown buttons and junk between buttons raise `ArgumentError` (all four methods);
- 150 random sets of 1–6 buttons out of 17 made-up ones (all kinds, `[*0]`, zero on both sides of
  `[A->B]`, multi-digit patterns) plus all 17 at once, `Random.new(2026)`: the optimised version
  must agree with the naive one in both parts.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

`bundle exec rake 'profile[5]'` (stackprof wall clock + memory_profiler), last measured before
2026-12-12 on the old two searches with `replace_digit`. Then part 2 was 60 % the search loop,
`Button#press` 12 %, `replace_digit` 15 %, `[oct]` 9 %; it allocated one string per reachable
value from `[oct]` plus the array of flags, and retained nothing. Since 2026-12-19 the `gsub`
replacement adds string allocations on every `[A->B]` press, which is where the 2× went.

## ActiveSupport

The solution does not use ActiveSupport.

## Spinel

- **Large numbers.** In part 1 the values are unbounded. In general three multi-digit `[A]` or
  `[*A]` easily exceed 2⁶³ (CRuby switches to Bignum, Spinel by default raises an exception on
  Int64 overflow), so for such input the Spinel binary stops where CRuby gives the exact sum.
  Part 2 stores only values ≤ 9,999 and the sum is at most 0 + … + 9,999 =
  49,995,000. The intermediate result of a press *before* the limit check is, however, bounded
  only by the buttons, so a huge `[*A]` could overflow there.
- **`Struct` field types.** `a` and `b` are strings for `:replace` (because of leading zeros in the
  pattern), integers elsewhere; `shift` is set only for `[A]`. If Spinel wants one type per field,
  it is enough to give the patterns a field of their own.
- **`seen` is an `Array` or a `Hash`** depending on the limit. Spinel compiled it (2026-12-12) and
  gives the same answers as CRuby.
- **Regexes:** the optimised version has them only in the parser (`token[/…/, 1]`, `case`/`when`
  with `Regexp`, no `$1`), but the naive `press_label` matches regexes on every press. The naive
  version also uses `repeated_permutation` and `product`. Both call methods with a splat
  (`gsub(*label.split("->"))`, `Button.new(:replace, *...)`). We did not check whether Spinel
  supports it.
- Otherwise only `Struct`, `case` on symbols, `Array`, `Hash`, `Integer#to_s(8)` and
  `String#gsub`.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`docs/benchmarks.md`](../../docs/benchmarks.md), including a comparison with Rust.

Those numbers predate the shared reference algorithm of 2026-12-19 (see above), so they describe
removed code where the two differ.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel without changes, and the binary gives the same answers
as CRuby (on the real input and on the examples). So the concerns in the section above did not
materialise for this code. Measurements of CRuby + YJIT vs. Spinel: [`spinel.md`](spinel.md).
