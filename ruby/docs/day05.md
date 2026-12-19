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

Our input has 9 buttons. In part 1, 94 distinct values are reachable (3, 15 and 75 new ones per
level), the largest is 999. In part 2 it is 8,652 values out of 10,000.

We take the display limit by numeric value (> 9,999), so a replacement result like "0000" is simply
0. The puzzle does not cover division by zero. We treat `[/0]` as a button that does nothing (both
versions). An unknown button (`[+1]`, `[*]`, …) raises `ArgumentError`.

## The Ruby solution

### Buttons

The parser (`buttons` → `button`) turns each label into
`Button = Struct.new(:action, :a, :b, :shift)`, where `a` and `b` are the numbers from the label as
in the puzzle (`[A->B]`), and `shift`, used only by `[A]`, is 10 to the number of A's digits.
`press(value)` is one `case` on the action:

| Button | `press` |
|---|---|
| `[A]` | `value * shift + A`, `shift = 10**digits(A)` computed in the parser (keeps leading zeros, `[05]` on 3 gives 305) |
| `[*A]` | `value * A` |
| `[/A]`, `[bksp]` | `value / A`, `[bksp]` is simply `[/10]` |
| `[A->B]`, single digit | `replace_digit`: recursively by digits from the right |
| `[A->B]`, longer patterns | `value.to_s.gsub(A, B).to_i` |
| `[oct]` | `value.to_s(8).to_i` |

Two details came for free:
- **A display showing zero** needs no special case for `[A]`: `0 * shift + A` is A.
  The same in the naive version: `"0" + "3"` is `"03"`, i.e. 3.
- **`replace_digit`** returns `value == a ? b : value` for a single-digit number, otherwise it
  calls itself on `value / 10` and `value % 10`. So zero behaves like the digit 0 (`[0->8]` on 0
  gives 8) and leading zeros disappear by themselves (`[1->0]` on 10 gives 0), exactly like
  `to_s.gsub.to_i`.

The parser drops `[/0]` (`filter_map`, `divide_button` returns `nil`): a button that changes
nothing cannot add any new value.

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

**Complexity:** part 1 O(P · H · T), part 2 O(V · T · c). P = 3 presses, H = 94 values,
T = 9 buttons, V ≤ 10,000 reachable values (8,652 for us, i.e. ~78,000 presses),
c ≤ 4 digits for `replace_digit` and `[oct]`. Memory O(V).

### Naive version

Works directly with the labels and with the display text (`press_label`, a regex on every press):
- `part_one_naive`: all sequences of 0 to 3 presses via `repeated_permutation`
  (1 + 9 + 81 + 729 = 820 sequences), each folded with `inject` from zero, then `uniq.sum`;
- `part_two_naive`: level-by-level BFS via `product` while new values keep appearing; values above
  9,999 are discarded.

The naive and the optimised version share only the extraction of labels from the input (`labels`).
Each has its own label interpretation and press, so the random test really checks them against
each other.

## Optimisations and measurements

Ruby 4.0.10, YJIT, benchmark-ips, real input. **Preliminary numbers from 2026-12-09:** other agents
were running at the same time (load average ~5–6). The lead agent will measure the benchmarks again
one by one. The final rows are from `rake 'bench[5]'`, the intermediate steps and rejected variants
from scripts outside the repository (same machine, same load).

| Version | Part 1 | Part 2 |
|---|---|---|
| naive (labels, text, no pruning / BFS via `product`) | 818 µs | 29.1 ms |
| **final** (2026-12-09, two searches; for the shared search of 2026-12-12 see [Readability review](#readability-review-2026-12-12)) | **14.2 µs** | **1.76 ms** |
| speed-up | 57× | 16.5× |

### Part 2 step by step

| Step | Time | What changed |
|---|---|---|
| 0. naive | 29.1 ms | regex on every press, strings, level-by-level BFS with `Array#-` |
| 1. `Struct` + `case`, DFS, array of flags, `tr` for `[A->B]` | 2.92 ms | parsing once, a set without hashing |
| 2. **`replace_digit` arithmetically (recursion)** | **1.77 ms** | no strings for the two `[A->B]` buttons |

Variants of step 1 (everything else the same):

| Variant | Time | |
|---|---|---|
| array of flags (final) | 2.92 ms | |
| `Hash` as a set | 3.64 ms | 1.24× slower |
| `Set` (`add?`) | 3.69 ms | 1.26× slower |
| level-by-level BFS with `flat_map` + `select` + `Set` | 4.62 ms | 1.58× slower, allocates an array per level |
| `gsub` instead of `tr` for single-digit patterns | 4.00 ms | 1.37× slower |
| polymorphic buttons (a `Struct` class for each kind, one `press`) | 3.34 ms | 1.14× slower |

Microbenchmark of a single operation on all values 0–9,999:

| Operation | Time / 10,000 values |
|---|---|
| `[A->B]`: `to_s.tr.to_i` | 1,250 µs |
| `[A->B]`: loop `% 10` / `/ 10` | 261 µs |
| `[A->B]`: `digits.map!.reverse!.join.to_i` | 4,840 µs |
| `[oct]`: `to_s(8).to_i` | 372 µs |
| `[oct]`: loop `& 7` / `>> 3` | 174 µs |
| `[*9]` for comparison | 37 µs |

Why:
- **The set as an array of flags.** There are at most 10,000 values and they are small integers, so
  "have I seen x?" is a single array index. `Hash` and `Set` have to hash and look up in a table.
- **One `Struct` with `case` instead of polymorphism.** Six classes with their own `press` look
  "more object-oriented", but the `button.press` call then sees six different classes (a megamorphic
  call site) and YJIT cannot specialise it. A `case` on a symbol is cheap for YJIT.
- **`[A->B]` without strings (the biggest gain).** The two `[A->B]` buttons cost more than half of
  the time. `to_s` and `tr` allocate two strings per press, and `tr` also builds its translation
  table every time. Arithmetic allocates nothing. Surprise: the **recursive** `replace_digit` is
  faster than a loop with `place *= 10` (1.87 vs. 2.29 ms in the same script run; the 1.77 ms of the
  final version is from `rake bench`). The recursion
  for a four-digit number is only 7 calls. *Hypothesis:* YJIT handles a short call cheaply,
  and the multiplication of `place` and the addition in the loop go away; we did not check the
  machine code. And it reads better.
- **General patterns stay with `gsub`.** Multi-digit `[12->3]` or `[1->23]` would be complicated
  arithmetically. The parser picks the fast path only for single-digit A and B, so the decision is
  made once at parse time, not on every press.

Rejected:
- **`[oct]` arithmetically.** The recursive `octal(v) = v < 8 ? v : octal(v >> 3) * 10 + (v & 7)`
  speeds up the whole of part 2 by only ~4 % (1.72 vs. 1.79 ms; the loop version the same).
  `to_s(8).to_i` is a one-liner and says exactly what the puzzle wants. The remaining 8,652
  allocations (see the profile) are the price of readability.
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
| naive: 820 sequences via `repeated_permutation` | 818 µs |
| levels with `frontier.product(buttons).map` + `uniq - seen` | 19.2 µs (from `rake bench`), 13.7 µs (script) |
| levels with `flat_map` + `uniq - seen` (final until 2026-12-11) | 14.2 µs (from `rake bench`), 8.9 µs (script) |
| levels with `each` loops and a `Hash` as the set (**the shared `reachable` since 2026-12-12**) | 6.8 µs (script) |

- **Pruning** does most of the gain: 171 presses instead of 2,358 (the total length of all 820
  sequences) and no regex per press.
- **`flat_map` instead of `product`** (1.5×): `product` allocates a small array for every
  value × button pair, `flat_map` with a nested `map` does not. It reads equally well, so accepted.
- **Rejected on 2026-12-09: loops with a `Hash`.** Another 1.3× faster, but twice as long and
  with a manually managed next level. The saving is ~2 µs (8.9 → 6.8 µs) on a task that takes
  microseconds. Since 2026-12-12 this is the shape of the shared search: the loops are what keep
  part 2 fast, and one search for both parts reads better than two short ones.
- Parsing (a regex on 9 labels) takes ~4.7 µs, roughly a third of the time of part 1.

### Readability review (2026-12-12)

The user's rule since 2026-12-12: readability mostly outweighs speed. Day 5 had two searches,
`sum_reachable` (part 1: levels with `flat_map`, `uniq` and `Array#-`) and `sum_on_display`
(part 2: DFS with a stack and an array of flags), and the display rule lived only in the second
one. They are now one `reachable(buttons, presses:, limit:)` (the idea of passing both limits to
one search comes from an external solution), with the display rule in one place. `Button#b` no
longer has two meanings: for `[A]` it used to hold the power of ten, now that is `shift`, and `b`
is only ever the B of `[A->B]`.

The first unified drafts were too slow for part 2 (the condition was to stay within ~10–20 %).
Measured in one script run (load average 9–17, provisional):

| Unified search, part 2 | Time | vs. the old DFS (1.77–1.83 ms) |
|---|---|---|
| `flat_map` + `uniq - seen` (the old part 1 search, with the limit) | 5.50 ms | 2.0× slower (vs. 2.70 ms in that noisier run) |
| `flat_map` + `select { seen.add?(x) }` with a `Set` | 4.77 ms | 1.8× slower (same run) |
| `each` loops with a `Set` or a `Hash` | 2.53–2.64 ms | 1.4× slower |
| `flat_map` + `filter_map`, flags under a limit | 4.07 ms | 2.2× slower |
| `each_with_object([])` + `each`, flags under a limit | 2.36 ms | 1.3× slower |
| **`pressed = []` + `each` loops, flags under a limit (final)** | **1.86–1.95 ms** | **1.05–1.07×** |

So the cost was the hashed set (the flags beat a `Set` or `Hash` by ~1.4×, as in the variants of
step 1 above) and the blocks called from C (`flat_map`, `filter_map`, `each_with_object`); plain
`each` loops are compiled together with their blocks by YJIT.

Before / after, the old and the new module raced in one benchmark-ips run (2026-12-12, YJIT, real
input; other agents were running, load average ~31–34, so provisional):

| | Part 1 | Part 2 |
|---|---|---|
| before (`sum_reachable` / `sum_on_display`) | 14.3 µs | 1.82 ms |
| after (`reachable`) | 12.2 µs | 1.95 ms (+7 %) |

`rake 'bench[5]'` right after (load average ~15): part 1 12.7 µs, part 2 1.96 ms. Lines in
`day05.rb`: 140 before, 144 after (one shared search of ~30 lines instead of two of 26, plus the
`shift` field and its comment).

## Tests

`bundle exec rake test TEST=test/day05_test.rb`. Every test runs for the naive and the optimised
version:

- puzzle examples: 4,268 and 35,332,647;
- every press mentioned in the puzzle (`[3]`, `[*11]`, `[/7]`, `[1->8]`, `[0->8]` on 0, `[oct]`,
  `[bksp]` down to 0) plus leading zeros (`[05]`), `[1->0]` on 10 and multi-digit patterns, always via
  `Button#press` and via the naive `press_label`;
- the fast path `replace_digit` against `gsub` for all 100 digit pairs on the values 0–999 (all digit layouts up to three places);
- display limit: 4,096 → 8,192 → nothing; `[12345]` is wider than the display (part 2 gives 0,
  part 1 without a limit 12,345 + 1,234,512,345 + 123,451,234,512,345);
- `[/0]` does nothing; buttons that never leave zero, and empty input, give 0;
- all ten digits cover the whole display (the sum 0–9,999);
- buttons separated by newlines and by `\r\n`;
- unknown buttons raise `ArgumentError` (all four methods);
- 150 random sets of 1–6 buttons out of 18 made-up ones (all kinds, `[*0]`, `[/0]`, zero on both
  sides of `[A->B]`, multi-digit patterns) plus all 18 at once, `Random.new(2026)`:
  the optimised version must agree with the naive one in both parts.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

`bundle exec rake 'profile[5]'` (stackprof wall clock + memory_profiler). The stackprof report was
not printed in this run, so the numbers are straight from the dump
(`bundle exec stackprof tmp/stackprof-05-partP.dump --text`).

- **Part 1** (measured on the old `sum_reachable`, before 2026-12-12): `Array#uniq` 15 %, `Array#map` + `flat_map` 17 %, `Array#-` 10 %, parsing
  (`String#scan`, `Regexp#===`, `flatten`) 22 %, GC 10 %. One run allocates 12.6 kB in 104
  objects, nothing is retained.
- **Part 2** (measured on the old `sum_on_display`, before 2026-12-12): the search loop + `Array#each` 60 % of self time, `Button#press` 12 %,
  `replace_digit` 15 %, `Integer#to_s` + `String#to_i` (`[oct]`) 9 %, GC 2 %. One run allocates
  430 kB in 8,709 objects: 8,652 strings from `[oct]` (346 kB) and the array of flags (80 kB);
  nothing is retained.

So the time of part 2 is mainly the search itself. The remaining allocations come from `[oct]`
(the rejected optimisation above).

## ActiveSupport

The solution does not use ActiveSupport.

## Spinel

- **Large numbers.** In part 1 the values are unbounded. On our input the largest is 999, but
  in general three multi-digit `[A]` or `[*A]` easily exceed 2⁶³ (CRuby switches to Bignum,
  Spinel by default raises an exception on Int64 overflow). Part 2 stores only values
  ≤ 9,999 and the sum is at most 0 + … + 9,999 = 49,995,000. The intermediate result of a press
  *before* the limit check is, however, bounded only by the buttons (at most 99,999 for us), so a
  huge `[*A]` would overflow there too.
- **`Struct` field types.** `a` and `b` are strings for `:replace` (because of leading zeros in the
  pattern), integers elsewhere; `shift` is set only for `[A]`. If Spinel wants one type per field,
  it is enough to give the general patterns a field of their own.
- **`seen` is an `Array` or a `Hash`** depending on the limit. Spinel compiled it (2026-12-12) and
  gives the same answers as CRuby.
- **Regexes:** the optimised version has them only in the parser (`scan`, `case`/`when` with
  `Regexp`, no `$1`), but the naive `press_label` matches regexes on every press. The naive version
  also uses `repeated_permutation` and `product`. Both call methods with a splat
  (`gsub(*label.split("->"))`, `replace_button(*...)`). We did not check whether Spinel supports it.
- Otherwise only `Struct`, `case` on symbols, recursion, `Array`, `Hash`, `Integer#to_s(8)` and
  `String#gsub`.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`docs/benchmarks.md`](../../docs/benchmarks.md), including a comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel without changes, and the binary gives the same answers
as CRuby (on the real input and on the examples). So the concerns in the section above did not
materialise for this code. Measurements of CRuby + YJIT vs. Spinel: [`spinel.md`](spinel.md).
