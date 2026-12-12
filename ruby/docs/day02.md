# Day 2: Fulminating Farmland (Ruby)

Solution: [`lib/advent_of_code/day02.rb`](../lib/advent_of_code/day02.rb) ·
tests: [`test/day02_test.rb`](../test/day02_test.rb) · benchmark: [`bench/day02.rb`](../bench/day02.rb) ·
Rust version: [`rust/docs/day02.md`](../../rust/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The points on a track repeat forever in a cycle of six colours `r o y g b v`. A robot stands on the
first (red) point. The program is one line of letters, and each letter sends the robot forward to the
nearest next point of that colour: 1–5 steps, or a whole lap (6) when it is the same colour it stands
on.

- **Part 1:** how far the robot travels with the program.
- **Part 2:** we may reorder the letters of the program. At each step the robot should get the one of
  the remaining letters that moves it furthest. How far does it travel now?

Whitespace (even in the middle of the program, and `\r\n`) is ignored. A letter other than the six
colours (say an upper-case `R`) is invalid input and raises `ArgumentError` (the same convention as
the other days, unified during `/simplify`). An empty program travels 0.

## The Ruby solution

Common start: `program(input)` removes whitespace (`String#delete`) and checks that nothing but
colours is left (`count("^roygbv").zero?`). Both methods run in C. On any other letter it raises
`ArgumentError`, so the public methods simply start with `program = program(input)`.

### Part 1: final position instead of a sum of distances

The robot only moves forward, so the distance travelled is **the index of the point where it ends**.
That is 6 × (number of full laps) + the colour of the last letter (r = 0 … v = 5). A new lap starts
every time the next colour in the cycle is not further than the current one (`color <= at`):

```ruby
at = 0 # red
laps = 0
color_indices(program).each do |color|
  laps += 1 if color <= at
  at = color
end
(LAP * laps) + at
```

`color_indices` converts the letters to numbers 0–5 with a single `tr(COLORS, "\0-\5").bytes`: `tr`
replaces `r` with byte 0, `o` with byte 1 and so on (range `\0-\5`), and `bytes` returns an array of
numbers. Both in C. The loop then only compares small numbers, without `%` and without searching for
letters.

The naive version (`part_one_naive`) is a literal sum of the distances between neighbouring letters
(with red at the start): `"r#{program}".each_char.each_cons(2).sum { distance(from, to) }`,
where `distance` is `(to − from − 1) mod 6 + 1`.

### Part 2: a closed formula

The greedy robot stands on red, so the furthest move (a whole lap) is the next red: it first uses up
**all** reds. Then the furthest is the nearest colour *behind* it (one back = 5 steps, two back = 4 …)
that still remains. It drives there and again uses up all letters of that colour. It no longer has the
colour it left, so it never returns to it. The robot therefore visits each colour only once, going
backwards: r → v → b → g → y → o, skipping empty ones.

Every letter costs a whole lap, except the jumps between colours. Together those fall short by exactly
the distance from red backwards to the last visited colour, i.e. to the **lowest non-red colour `c`**
present in the program (o = 1 … v = 5). The shortfall is `6 − c`, so:

> **result = 6 · (n − 1) + c**, or **6 · n** when the program contains only reds (or is empty).

```ruby
last_stop = AFTER_RED.find { |color| program.include?(color) }   # %w[o y g b v]
return LAP * program.size unless last_stop

(LAP * (program.size - 1)) + COLORS.index(last_stop)
```

`String#include?` is a search in C, at most five passes and usually just one.
Check on the examples: `rybryb` (n = 6, lowest y = 2) → 30 + 2 = 32; `groovyyoyo`
(n = 10, o = 1) → 54 + 1 = 55. Our input has <redacted> letters and contains orange:
6 · <redacted> + 1 = **<answer>**.

The naive version (`part_two_naive`) literally simulates the greedy rule: counts of the remaining
letters in a hash (`chars.tally`), at each step `max_by` distance over the remaining colours, remove
one letter. The distances to different colours are always different, so ties never occur.

**Complexity:** both final parts O(n) (one pass for the whitespace and the letter check), memory O(n)
for the copy of the program without whitespace (plus the number array in part 1). The naive parts
O(n) and O(6n) respectively, but with an allocation for each letter.

## Optimisations and measurements

Ruby 4.0.10, YJIT on, benchmark-ips, real input (<redacted> letters, colours r, o, g, b, v).
**The numbers are preliminary:** measured on 2026-12-09, while other agents were running in parallel
(load average ≈ 5–7). The ratios between versions within one run hold; the absolute times will be
re-measured sequentially.

| Part | Version | Time | |
|---|---|---|---|
| 1 | naive: `each_cons(2)` + `distance` | 134 µs | |
| 1 | **final:** `tr` + `bytes` + lap counting | **9.9 µs** | 13.5× faster |
| 2 | naive: simulation over `tally` | 460 µs | |
| 2 | **final:** formula + `include?` | **1.45 µs** | ≈ 320× faster |

`program(input)` alone (delete whitespace + letter check) takes 1.33 µs, so the final part 2 is
practically just reading the input.

### Part 1: variants (whole call including `program`, microbenchmark)

| Variant | Time | Note |
|---|---|---|
| stepping point by point (`loop` + `position % 6`) | 238 µs | the most literal, ~3.7 steps per letter |
| `each_char.sum` + `distance` (`COLORS.index`) | 97 µs | |
| naive `each_cons(2).sum` | 131 µs | `each_cons` allocates an array for each pair |
| regex for laps `scan(/(?=.)r?o?y?g?b?v?/)` | 76 µs | rejected |
| `each_byte` with a block + byte → colour table, lap counting | 23 µs | rejected |
| **`tr` + `bytes` + `Array#each`** (final) | **9.8 µs** | |
| `while` + `getbyte` + table | 5.6 µs | now `part_one_fast` (previously rejected) |

Why:
- **A better formulation before micro-optimisation.** "Distance = final position" replaces `%` and
  the "0 → 6" condition with a single comparison `color <= at`.
- **`each_byte`/`each_char` with a block are slow, `Array#each` is fast.** The measured effect is
  clear-cut; the explanation is a *hypothesis* (not verified by looking into YJIT): `String#each_byte`
  is a C method that calls a Ruby block for each byte (the C → Ruby transition costs), whereas
  `Array#each` has been written in Ruby since Ruby 3.4, so YJIT can compile it together with the block
  into one piece of machine code. It therefore pays to build the array in C first (`tr` + `bytes`) and
  only then iterate over it: 23 µs → 10 µs, including the array allocation (the same lap-counting
  algorithm, measured as a whole call).
- **Rejected: regex for laps.** The regular expression `r?o?y?g?b?v?` greedily finds the longest
  ascending run of colours, i.e. one lap, and the number of matches is the number of laps. It is a
  neat trick, but 8× slower (probably trying six optional groups at each position and one string per
  match), and it needs a lookahead so that it does not count an empty match at the end.
- **`while` + `getbyte`: now `part_one_fast`.** 1.75× faster than the final version (it does not
  allocate an array), but the manual index and the 256-entry table are much harder to read, which is
  why it was originally rejected. The user's decision of 2026-12-09: keep both, the readable optimised
  version and the fastest measured one. `part_one_fast` calls the same `program(input)`, so the letter
  check (`ArgumentError`) is the same, and then reads the bytes directly from the string via the
  table `COLOR_BY_BYTE` (byte → colour index). Measurement (`rake 'bench[2]'`, YJIT, real input;
  other agents were running at the same time, load average ≈ 4): optimised 9.89 µs,
  **fast 5.59 µs (1.77×)**, naive 128 µs. For part 2 there is no faster variant (the only faster
  attempt skipped the letter check), so there is no `part_two_fast`.

### Part 2: variants (whole call including `program`, microbenchmark)

| Variant | Time | Note |
|---|---|---|
| naive: simulation, `max_by` over the remaining colours in `tally` | 460 µs | |
| simulation, tries colours from the furthest and takes the first remaining | 748 µs | a "smarter" simulation, but slower (`map` + `find` allocate at every step) |
| formula, lowest colour via `chars.tally` | 55 µs | `chars` allocates a string per letter |
| formula, `delete("r").each_char.min_by` | 49 µs | |
| formula, `delete("r")` + `tr` + `bytes.min` | 5.6 µs | |
| formula, `include?` for each colour | 1.68 µs | |
| **the same, colours as the constant `AFTER_RED`** (final) | **1.39 µs** | `COLORS.chars.drop(1)` allocated 7 objects per call |
| the same without the letter check | 1.28 µs | rejected |

Why:
- **A better algorithm beats any micro-optimisation:** the formula needs only the program length and
  which colours it contains. Simulation (even the smarter one) stands no chance.
- **The cheapest question is "is it there?" in C.** `include?` stops at the first occurrence (that it
  is memchr is an assumption; we did not read the CRuby sources). Orange is already at position 12 in
  our input, so one short pass is enough.
- **A constant instead of `COLORS.chars.drop(1)`:** stackprof showed `String#chars` at 8 % of the
  time of part 2. After moving it into a constant 1.68 → 1.39 µs (−17 %).
- **Rejected: skipping the letter check.** It saves ~0.1–0.4 µs, but an invalid input would silently
  give a meaningless number instead of an error.

## Tests

`bundle exec rake test TEST=test/day02_test.rb` (7 tests, ~28,700 assertions). Except for the last
two, each test runs for all versions (naive, optimised and, in part 1, also fast):

- examples from the puzzle: part 1 `obbvb` (file `data/examples/02.txt`) → 16 and inline `roygbv` → 11,
  `vbgyor` → 30, `vvvvvv` → 35; part 2 `rybryb` (`data/examples/02-2.txt`, read via
  `example(2)`) → 32 and inline `vrvbvg` → 33, `groovyyoyo` → 55, `roygbvroygbvroygbv` → 103;
- short programs: empty → 0, `r` → 6, `rrr` → 18, `o` → 1, `v` → 5, `vr` → 6 / 11
  (in part 2 the `r` moves to the front);
- whitespace anywhere, including a tab and `\r\n`;
- unknown letters (`R`, `x`, `-`) → `ArgumentError` for all five methods;
- **all** programs of length 0–5 from the six colours (9,331 programs): the optimised versions must
  match the naive ones. Without any randomness, this covers programs without red, with only red and
  with a single colour, i.e. all branches of the part 2 formula;
- 200 random programs of length 0–500 (`Random.new(2026)`), each from a random subset of colours,
  so that programs without orange or with only one colour also occur.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`
(<answer> and <answer>).

## Profiling

`bundle exec rake 'profile[2]'`. A call takes only 1–10 µs, so stackprof (wall, interval
100 µs, 2 s of repeated calls, ~20,000 samples) mostly sees C methods:

- **Part 1:** the `Array#each` loop + the body of `part_one` 54 %, `String#bytes` 26 %,
  `String#delete` 7 %, `String#tr` 6 %, `String#count` 3 %, GC 2 %.
- **Part 2:** `String#delete` 62 %, `String#count` 24 %, GC 4 %, the rest is the profiler loop
  overhead. Before the constant `AFTER_RED` was introduced, there was also `String#chars` 8 % and
  GC 7 %.

memory_profiler, one run on the real input (nothing is retained, retained 0 B):

| Method | Allocated | Objects |
|---|---|---|
| `part_one` | 10.9 kB | 4: 1 in `program` (the string without whitespace), 3 in `color_indices` (the result of `tr`, the array from `bytes`) |
| `part_two` | 1.1 kB | 1: just the string without whitespace (before `AFTER_RED` 9 objects, 1.5 kB) |
| `part_one_naive` | 88 kB | 2,152 (a string per letter, an array per pair) |
| `part_two_naive` | 111 kB | 2,149 (a string per letter from `chars`, key arrays at every step) |

## ActiveSupport

The solution does not use ActiveSupport.

## Spinel

- **Number size:** the largest value is the result, at most 6 · n (6,432 for our input).
  Int64 overflow is not a risk here, not even for a much longer program.
- **To verify that Spinel supports:** `String#delete` and `String#count` with a character set
  (including the negation `"^roygbv"`), `String#tr` with the range `"\0-\5"`, `String#bytes`,
  `String#include?`, `Array#find`, `or return` after an assignment, `Integer#%` with a negative left
  operand (naive `distance`: Ruby returns a non-negative remainder, C does not). The naive version also
  uses `each_cons`, `tally`, `max_by` and `tap`.
- `part_one_fast`: the table `COLOR_BY_BYTE` is built when the module loads, via
  `Array.new(256).tap` and `each_byte.with_index` (an enumerator without a block); if Spinel could not
  handle that, it is enough to write it as a literal. The loop itself is just `while`, `getbyte` and
  array indexing.
- Also to verify: a local variable with the same name as a method (`program = program(input)`)
  and a block in `tap` that assigns to an outer local variable (naive part 2).
- No `eval`, `send`, refinements or global state. The constants are frozen strings and arrays.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`benchmarks.md`](benchmarks.md), including a comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel unchanged, and the binary gives the same answers as CRuby
(on the real input and the examples). The concerns in the section above thus did not materialise for
this code. Measurements of CRuby + YJIT vs. Spinel: [`spinel.md`](spinel.md).
