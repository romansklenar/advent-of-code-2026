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

## Best variant

None: the best is the reference (`part_one` / `part_two`). Every port already shared this algorithm,
and the code changed by one line for the shared reference, so nothing faster was replaced.

## The Ruby solution

Common start: `read_program(input)` removes whitespace (`String#delete`) and checks that nothing but
colours is left (`count("^roygbv").zero?`). Both methods run in C. On any other letter it raises
`ArgumentError`, so the public methods simply start with `read_program(input)`. (Until 2026-12-12 the
method was called `program`, and `program = program(input)` shadowed it with a local variable.)

### Part 1: final position instead of a sum of distances

The robot only moves forward, so the distance travelled is **the index of the point where it ends**.
That is 6 × (number of full laps) + the colour of the last letter (r = 0 … v = 5). A new lap starts
every time the next colour in the cycle is not further than the current one (`color <= at`):

```ruby
at = 0 # red
laps = 0
color_indices(read_program(input)).each do |color|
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
backwards: r → v → b → g → y → o, skipping empty ones. In other words, part 2 is part 1 of the
program sorted into the order `rvbgyo` (the puzzle's own examples: `rybryb` → `rrbbyy`,
`vrvbvg` → `rvvvbg`).

Now count that sorted program the way part 1 does, *distance = 6 · laps + final colour*
(since 2026-12-12 the code comment argues this way; before, it argued with the shortfall of the
jumps between colours, which gives the same formula):

- every red starts a new lap (red after red);
- the first letter after the reds is a step *forward* from red (any colour is further than red),
  so it does not start a lap;
- every later letter starts a lap: either the same colour again, or a colour behind the current one;
- the robot ends on the last colour it visits, the **lowest non-red colour `c`** in the program
  (o = 1 … v = 5).

> **result = 6 · (n − 1) + c**, or **6 · n** when the program contains only reds (or is empty).

```ruby
program = read_program(input)
last_color = AFTER_RED.find { |color| program.include?(color) }   # %w[o y g b v]
return LAP * program.size unless last_color # only reds: a lap each, ending on red

(LAP * (program.size - 1)) + COLORS.index(last_color)
```

`String#include?` is a search in C, at most five passes and usually just one.
Check on the examples: `rybryb` (n = 6, lowest y = 2) → 30 + 2 = 32; `groovyyoyo`
(n = 10, o = 1) → 54 + 1 = 55. Our input contains orange, so its answer is 6 · (n − 1) + 1,
the accepted answer (see `data/answers.txt`).

The naive version (`part_two_naive`) literally simulates the greedy rule: counts of the remaining
letters in a hash (`chars.tally`), at each step `max_by` distance over the remaining colours, remove
one letter. The distances to different colours are always different, so ties never occur.

**Complexity:** both final parts O(n) (one pass for the whitespace and the letter check), memory O(n)
for the copy of the program without whitespace (plus the number array in part 1). The naive parts
O(n) and O(6n) respectively, but with an allocation for each letter.

## Optimisations and measurements

Ruby 4.0.10, YJIT on, benchmark-ips, real input.
**The numbers are preliminary:** measured on 2026-12-09, while other agents were running in parallel
(load average ≈ 5–7). The ratios between versions within one run hold; the absolute times will be
re-measured sequentially.

| Part | Version | Time | |
|---|---|---|---|
| 1 | naive: `each_cons(2)` + `distance` | 134 µs | |
| 1 | **final:** `tr` + `bytes` + lap counting | **9.9 µs** | 13.5× faster |
| 2 | naive: simulation over `tally` | 460 µs | |
| 2 | **final:** formula + `include?` | **1.45 µs** | ≈ 320× faster |

`read_program(input)` (then called `program`) alone (delete whitespace + letter check) takes
1.33 µs, so the final part 2 is practically just reading the input.

### Part 1: variants (whole call including `read_program`, microbenchmark)

| Variant | Time | Note |
|---|---|---|
| stepping point by point (`loop` + `position % 6`) | 238 µs | the most literal, ~3.7 steps per letter |
| `each_char.sum` + `distance` (`COLORS.index`) | 97 µs | |
| naive `each_cons(2).sum` | 131 µs | `each_cons` allocates an array for each pair |
| regex for laps `scan(/(?=.)r?o?y?g?b?v?/)` | 76 µs | rejected |
| `each_byte` with a block + byte → colour table, lap counting | 23 µs | rejected |
| **`tr` + `bytes` + `Array#each`** (final) | **9.8 µs** | |
| `while` + `getbyte` + table | 5.6 µs | `part_one_fast` 2026-12-09 to 2026-12-12, then rejected for readability |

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
- **`while` + `getbyte`: rejected for readability (2026-12-12).** 1.75× faster than the final version
  (it does not allocate an array), but the manual index and the 256-entry table are much harder to
  read, which is why it was originally rejected. From 2026-12-09 (the user's decision then: keep the
  readable and the fastest version side by side) it lived on as `part_one_fast`: the same
  `program(input)` check, then the bytes read in place through the table `COLOR_BY_BYTE`
  (byte → colour index). Measurement then (`rake 'bench[2]'`, YJIT, real input; other agents were
  running, load average ≈ 4): optimised 9.89 µs, **fast 5.59 µs (1.77×)**, naive 128 µs. Last
  measurement before removal (2026-12-12, head-to-head in one process, load average ≈ 9, provisional):
  main 10.0 µs, fast 5.77 µs (1.74×). On 2026-12-12 the user decided that readability mostly
  outweighs speed and that a twin saving only a few µs goes; this one saved ~4 µs per call, so it
  was removed together with `COLOR_BY_BYTE`. For part 2 there never was a faster variant (the only
  faster attempt skipped the letter check).

### Part 2: variants (whole call including `read_program`, microbenchmark)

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

### Readability pass (2026-12-12)

- `part_one_fast` and `COLOR_BY_BYTE` removed (see above);
- `program(input)` renamed to `read_program(input)`, so no local variable shadows the method any
  more (`part_one` and `part_one_naive` now need no local at all);
- the part 2 comment now explains the formula with part 1's "laps + final colour" view;
- a test oracle (the idea from another solver's solution, ukdave): sort the letters into `rvbgyo`
  and run part 1 on the result.

`lib/advent_of_code/day02.rb`: 101 → 78 lines. Timing (provisional, other agents running, load
average ≈ 9, head-to-head in one process): part 1 old main 10.0 µs, new 10.3 µs (within error, the
code of the loop did not change); part 2 1.39 µs both. `rake 'bench[2]'` before (load ≈ 12–22):
part 1 optimised 16.0 µs, fast 12.2 µs (within error under that load), naive 208 µs; part 2 2.11 µs,
naive 991 µs. After (load ≈ 14–36): part 1 10.1 µs, naive 135 µs; part 2 1.43 µs, naive 470 µs.

## Tests

`bundle exec rake test TEST=test/day02_test.rb` (9 tests, ~28,500 assertions). Except for the oracle
tests and the last two, each test runs for both versions (naive and optimised):

- examples from the puzzle: part 1 `obbvb` (file `data/examples/02.txt`) → 16 and inline `roygbv` → 11,
  `vbgyor` → 30, `vvvvvv` → 35; part 2 `rybryb` (`data/examples/02-2.txt`, read via
  `example(2)`) → 32 and inline `vrvbvg` → 33, `groovyyoyo` → 55, `roygbvroygbvroygbv` → 103;
- short programs: empty → 0, `r` → 6, `rrr` → 18, `o` → 1, `v` → 5, `vr` → 6 / 11
  (in part 2 the `r` moves to the front);
- whitespace anywhere, including a tab and `\r\n`;
- unknown letters (`R`, `x`, `-`) → `ArgumentError` for all four methods;
- the greedy rearrangement oracle: sorting by `rvbgyo` turns the puzzle's `rybryb` into `rrbbyy` and
  `vrvbvg` into `rvvvbg` (both shown in the puzzle), and `part_two(program) ==
  part_one(rearranged)` for all 9,331 programs of length 0–5 and 100 random ones up to 500 letters.
  This checks the closed formula independently of the naive greedy simulation;
- **all** programs of length 0–5 from the six colours (9,331 programs): the optimised versions must
  match the naive ones. Without any randomness, this covers programs without red, with only red and
  with a single colour, i.e. all branches of the part 2 formula;
- 200 random programs of length 0–500 (`Random.new(2026)`), each from a random subset of colours,
  so that programs without orange or with only one colour also occur.

`test/answers_test.rb` checks both parts on the real input against the accepted answers in
`data/answers.txt`.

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
| `part_one` | 10.9 kB | 4: 1 in `read_program` (the string without whitespace), 3 in `color_indices` (the result of `tr`, the array from `bytes`) |
| `part_two` | 1.1 kB | 1: just the string without whitespace (before `AFTER_RED` 9 objects, 1.5 kB) |
| `part_one_naive` | 88 kB | 2,152 (a string per letter, an array per pair) |
| `part_two_naive` | 111 kB | 2,149 (a string per letter from `chars`, key arrays at every step) |

## ActiveSupport

The solution does not use ActiveSupport.

## Spinel

- **Number size:** the largest value is the result, at most 6 · n.
  Int64 overflow is not a risk here, not even for a much longer program.
- **To verify that Spinel supports** (written before the first compile; all of it turned out fine,
  see "Spinel: verified"): `String#delete` and `String#count` with a character set (including the
  negation `"^roygbv"`), `String#tr` with the range `"\0-\5"`, `String#bytes`, `String#include?`,
  `Array#find`, `return ... unless` after an assignment, `Integer#%` with a negative left operand
  (naive `distance`: Ruby returns a non-negative remainder, C does not). The naive version also uses
  `each_cons`, `tally`, `max_by` and `tap`, and a block in `tap` that assigns to an outer local
  variable (naive part 2).
- History: the removed `part_one_fast` built the table `COLOR_BY_BYTE` via `Array.new(256).tap` and
  `each_byte.with_index`, and the old code shadowed the method `program` with a local variable of
  the same name; Spinel compiled both.
- No `eval`, `send`, refinements or global state. The constants are frozen strings and arrays.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`docs/benchmarks.md`](../../docs/benchmarks.md), including a comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel unchanged, and the binary gives the same answers as CRuby
(on the real input and the examples). The concerns in the section above thus did not materialise for
this code. Measurements of CRuby + YJIT vs. Spinel: [`spinel.md`](spinel.md).

On 2026-12-12 the readability version was compiled again from a temporary entry with the remaining
four methods: the binary gives CRuby's answers on the real input, both example files and `vrvbvg`.
`spinel/day02.rb` has since been regenerated by `rake spinel:entries` and lists only those four.
