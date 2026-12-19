# Day 7: Lava Flows (Ruby)

Solution: [`lib/advent_of_code/day07.rb`](../lib/advent_of_code/day07.rb) ·
tests: [`test/day07_test.rb`](../test/day07_test.rb) · benchmark: [`bench/day07.rb`](../bench/day07.rb) ·
Rust version: [`rust/docs/day07.md`](../../rust/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each input line places a named location in the plane in one of three ways: by fixed
coordinates, by an offset `(dx, dy)` from another location, or exactly halfway between two
other locations. Part 1: where is `SHOVEL`? Part 2: where is `X`? The answer is the text `x,y`.

What is interesting about the input (found while solving; matches the notes on the Rust version):

- Names are **not unique**, even though the puzzle says they are: 790 lines, 891 distinct names,
  some locations are described two or three times (always consistently).
- Descriptions can form cycles (`P` is between `Q` and `C`, `Q` is between `P` and `T`).
- `X` has no line of its own. It only appears as a *neighbour* in another line ("`W` is between
  `C` and `X`"). If we only go "from the known to the unknown", we never find `X`. Only when we
  subtract the two descriptions of `W` from each other do we get `X = T`.
- The second example `data/examples/07-2.txt` is **not from the puzzle**: part 2 has no example
  of its own. We wrote it ourselves (while solving in Rust) to match exactly the situation with `W`.

## Shared reference algorithm (2026-12-19)

`part_one` / `part_two` are the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)):
this port's scheme below (±1 pivots, lazy back-substitution, one solver for both parts). The
other ports keep fractions as pairs of checked 64-bit integers and refuse one that overflows.
Ruby keeps `Rational` (exact, and the readable choice) with no 64-bit limit: where another port
refuses, Ruby gives the exact location. A hand-written fraction pair would read worse. (A check
of every numerator and denominator against signed 64 bits, `Int64.check_fraction`, was added and
removed again the same day: user decision, Ruby keeps its arbitrary precision.) On our input
nothing comes near 64 bits.

Timing: our own warm loop under CRuby + YJIT, one process per run, before and after on the same day, load average 3.4–4.2 with other agents running, so provisional: both parts 1.9 → 2.7 ms, most of it the 64-bit checks, which are gone again (not re-measured since).

## Best variant

None: the best is the reference (`part_one` / `part_two`). The shared reference kept this port's
solver, and with the 64-bit checks gone again the code it replaced is no faster: re-measured
2026-12-19 (our own warm loop, alternating in one process, load average ≈ 4), both parts
1.8–1.95 ms in either version.

## The Ruby solution

*This section still describes the solver; the bounds are described in the section above.*

We do not try to decide which rule to use when. Each line is a **linear equation** and the
task is a system of equations:

| Line | Equation |
|---|---|
| `N is at p` | `N = p` |
| `N is d from B` | `N − B = d` |
| `N is between A and B` | `2N − A − B = 0` |

Two tricks keep the code short:

- **A position is a `Complex`** (`x + y·i`). One equation thus carries both coordinates at
  once, and adding, subtracting and dividing complex numbers does exactly what we need.
- **Exact fractions.** The midpoint of two points can have half coordinates. So Ruby divides
  via `Rational` (`1r / k`) and nothing is rounded. Only an integer result is converted to
  text (`coordinates`). A location that ends up on half coordinates has no answer (`nil`).

An equation is a `Struct` `Equation(terms, value)`, where `terms` is a hash
`{ name => coefficient }`. Names are symbols (`to_sym`). Coefficients are added up, so
`A is between A and B` correctly becomes `A − B = 0`.

**The naive version** (`part_*_naive`, `eliminate_naive`) is textbook Gauss–Jordan
elimination. It reduces each new equation by all existing rows (it goes through all of them).
The pivot is the first name in the row; the row is divided by it and the new pivot is
immediately cancelled from **all** older rows. A location is determined when its row contains
only itself. Complexity O(r²) just for going through the rows (r = 790 equations), and every
operation works with fractions.

**The final version** (`locate`, `eliminate`, `substitute_pivots`):

1. **Forward elimination without back substitution.** A new equation gets rid of all pivots
   that occur in it and becomes the row of a new pivot. Older rows do not change.
2. **Lazy back substitution with "path compression".** Before we substitute a pivot's row, we
   first update that row *in place*. Then it contains only free names, so one pass is enough,
   and the next reader of that row finds it done. It is the same idea as path compression in
   union-find. At the end we substitute into only one row, the one we read (`SHOVEL` or `X`).
   Since 2026-12-12 the "update that row first" is an explicit stack instead of recursion
   (see [Readability and robustness revision](#readability-and-robustness-revision-2026-12-12)).
3. **A pivot with coefficient ±1** (`unit_pivot`, `normalise`). Dividing by ±1 means
   multiplying by ±1, so integers stay integers. Only division by two produces a `Rational`.
   A row with coefficient 1 is not multiplied at all.
4. A contradiction (an equation reduces to `0 = non-zero`) gives `nil`, **anywhere** in the
   input, even if it does not concern the location we are looking for. The Rust version and
   the README ("nil when there is no answer") behave the same way.

Both parts call the same function, just with a different name: `locate(input, :SHOVEL)` and
`locate(input, :X)`.

**Complexity:** parsing O(n). Elimination is O(n³) in the worst case like any Gaussian
elimination (dense fill-in), but on the sparse input it is almost linear: after forward
elimination rows have 1–10 terms (mostly 1–3). Memory O(n).

**Why it is correct:** whether a location is determined, and its value, are properties of the
system (the unit vector lies in the row space of the matrix), not of the elimination order or
the choice of pivots. So both versions must give the same result. A randomised test checks
this for *every* name.

## Optimisations and measurements

Ruby 4.0.10, YJIT on, benchmark-ips, real input (790 lines). **Measured on 2026-12-09 under
parallel load** (load average ≈ 4, other agents were running at the same time), so the numbers
are preliminary. The main team will re-measure them one at a time. Ratios within one table are
more reliable than absolute numbers.

`rake 'bench[7]'` (both parts cost the same; they differ only in the name we read):

| Version | part 1 | part 2 | |
|---|---|---|---|
| naive: Gauss–Jordan over everything | 24.6 ms | 25.2 ms | |
| **final** | **1.47 ms** | **1.48 ms** | ~17× faster |

Breakdown by step, all of part 2 including parsing, **a single run** (ablation in a helper
script, all variants with the same parser):

| Elimination variant | Time |
|---|---|
| naive Gauss–Jordan (each new pivot into all rows) | 25.97 ms |
| forward + repeated passes (no row updates), first name as pivot | 2.39 ms |
| forward + repeated passes, pivot ±1 | 1.60 ms |
| forward + lazy update, first name as pivot | 2.45 ms |
| **forward + lazy update, pivot ±1 (final)** | **1.54 ms** |

Parsing (a single run):

| Parser | Time |
|---|---|
| first version: string keys, `terms(name => k, ...)` with `each_with_object` + `reject`, `Complex(*split.map)` | 844 µs |
| string keys, `terms([name, k], ...)` with `Hash.new(0)` + `delete_if`, `x, y = split(",")` | 725 µs |
| final until 2026-12-12: the same with symbols | 692 µs |
| **since 2026-12-12: three anchored regexes, `ArgumentError` on any other line** | **+10–14 %** (see below) |

Why:
- **The biggest gain (~10×) is skipping back substitution into all rows.** After each new
  pivot the naive version goes through all of up to 790 rows. That is ~300,000 passes, plus
  fractions in all rows (2,551 `Rational` values).
- **Pivot ±1: another ~1.5×.** With the first name as pivot, every "between" equation is
  divided by two (`2N − A − B`) and everything after that is fractions. A `Rational` is a heap
  object and every operation on it allocates. With pivot ±1 the coefficients stay integers
  and fractions appear only where they really arise: the rows hold 768 `Rational` values
  instead of 3,412 with the first name as pivot.
- **Lazy update instead of repeated passes:** only ~4 % on the real input (chains are short,
  recursion depth is at most 7). The worst case decided it, though: repeated passes do not
  update rows, so every new equation that touches the end of a long chain walks the whole
  chain again. A chain of 1,000 offsets written backwards and 2,000 midpoints attached to its
  end: **0.74 s** with passes versus **0.010 s** with lazy update. For a chain of 3,000 it is
  2.16 s versus 0.012 s, i.e. quadratic versus linear.
- **Symbols instead of strings:** a hash with a string key copies an unfrozen string and
  hashes its content on every lookup. A symbol is a single object and is hashed by identity.
  In parsing this gave ~5 % (table above). We saw a speed-up of the elimination only when
  comparing two separate runs under load, so we do not quote a number for it.
- `Hash.new(0)` + `+=` + `delete_if` is faster than `each_with_object` over hash arguments
  + `reject`: one intermediate collection and one new hash fewer.

Rejected:
- **Propagation "from the known" for part 1** (a queue of equations with a single unknown, no
  elimination): 1.14 ms versus 1.56 ms (1.37×). But propagation handles neither cycles nor
  part 2. It would be a second solution next to elimination (~25 lines), which in addition
  would not find a contradiction in an unrelated part of the input. Not worth it for 0.4 ms.
  (It was the first attempt while exploring the input: it found `SHOVEL`, not `X`.)
- **Propagation as a pre-step before elimination for part 2:** 2.99 ms versus 2.95 ms without
  it (older code, but the same ratios). Elimination solves equations with one unknown just as
  cheaply.
- **Gauss–Jordan with an index of "which rows mention a name"** (so that a new pivot is
  substituted only into rows where it occurs): 3.13 ms versus 1.49 ms, and quadratic on a
  reversed chain (chain of 10,000: 16 s), because the free end of the chain is in every row.
- **Sorting equations by number of terms** (first `at`, then offsets, then midpoints): 6 %,
  not worth the `sort_by` and the explanation.
- **Union-find with offsets for `at`/`from` lines** (the final Rust version): not tried. In
  Ruby it would be a second data structure with its own contradiction logic, and elimination
  is already only ~45 % of the time. The rest is parsing and GC.

**Recursion limit (until 2026-12-12):** `substitute_pivots` was recursive and went as deep as
the chain of not-yet-updated rows is long. On the real input that is 7 levels. A chain of
offsets written entirely backwards exhausted the Ruby stack at around ~3,500 links without
YJIT (`SystemStackError`); the naive version handles such input. We first left it at that
("an explicit stack would cost readability"); on 2026-12-12 robustness won and the recursion
became an explicit stack, see the next section.

## Tests

*Since 2026-12-19 also `test_numbers_beyond_64_bits_are_exact`: coordinates beyond 64 bits come back exact, and a midpoint of two such coordinates is still recognised as between grid points.*

`bundle exec rake test TEST=test/day07_test.rb`. Apart from the two exceptions below, every
check runs for both `locate` and `locate_naive` (or `part_*` and `part_*_naive`):

- the example from the puzzle: `10185,13797`; part 2 gives `nil` (there is no `X` in the
  example);
- intermediate steps of the example (`B`, `D`, `C`), and `G` stays unknown (offset from `H`,
  which is never placed);
- our second example: `9,5` and `10,7`;
- `X` determined only by two descriptions of a neighbour (`W` between `C` and `X`, `W` between
  `C` and `T`); `W` itself stays unknown;
- repeated descriptions, a solvable cycle (`P`/`Q`) and an unsolvable cycle (`S`/`T` describe
  only each other);
- a contradiction at the location we look for and elsewhere in the input, and
  `Y is +1,+0 from Y` → `nil`;
- half coordinates: the location `1/2,0` gives `nil`, but `X` computed through it comes out
  whole (`1,0`);
- parser: `\r\n`, blank lines, `between A and A`, `A is +0,-0 from A`, a long name, empty input;
- malformed lines raise `ArgumentError` in all four functions (since 2026-12-12): `A is between B`
  (used to be read as `A = B`), `... between B and C and D`, `A is foo` (used to be a
  `NoMethodError`), a missing or third coordinate, an offset without a `from` name, an offset
  with one number, a missing `is`, trailing words, non-numeric coordinates;
- a chain of offsets written backwards: 10,000 links only for `locate` (until 2026-12-12 it was
  1,000, because the recursion overflowed at ~3,500; the old code fails this test with
  `SystemStackError`; the naive version, quadratic here (0.5 s for 1,000 links), was not run
on it; we know the
  result `10000,20000` in advance), both versions on a chain of 200 links;
- 300 random inputs (`Random.new(2026)`) generated from real positions: anchors, offsets in
  both directions, midpoints (also with half coordinates), neighbours without a line of their
  own, redundant descriptions and cycles. Sometimes a contradiction is added and the lines are
  shuffled. **Every name** in the input is compared: the naive elimination (`eliminate_naive`)
  runs once per input and the test reads the expected answers from its rows the same way as
  `locate_naive`; `locate` is called for each name separately. The test checks that every
  outcome occurred often enough (with seed 2026: 2,764 determined locations, 1,733
  undetermined, 354 names in inputs with a contradiction). Checking that the test really
  guards something: a variant without the row update in `substitute_pivots` failed three
  tests, including the randomised one.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

Profiled before the 2026-12-12 revision (the `split` parser and the recursion; not re-profiled since).

`bundle exec rake 'profile[7]'`, stackprof (wall clock, part 2; part 1 looks the same). Parsing is ~40 % (`String#split` 11 %, `equation` + `terms` +
`String#to_sym` ~15 % self time), elimination ~45 % (`substitute_pivots` 30 % in total, of
which `cancel` 21 %, pivot search `Enumerable#find` 5 %, `Integer`/`Rational`/`Complex`
arithmetic ~10 %) and GC 14 %.

memory_profiler (`rake profile[7]`, part 2): one run allocates 1.26 MB in 24,174 objects and
nothing is retained (retained 0 B). Breakdown by class (separate run, same counts ±1): 8,622 arrays (`split`, `[name, coefficient]` pairs, `keys`), 6,744 strings (words
from `split`), 3,783 `Rational`, 2,559 `Complex`, 885 dynamic symbols, 791 hashes and 790
`Equation`. The next step would be a parser that does not allocate words (e.g. `scan` with a
single regex), but on other days regex was slower than `split`.

## ActiveSupport

The solution does not use ActiveSupport.

## Spinel

For later AOT compilation we need to check (we do not yet know what Spinel supports):

- **`Complex` and `Rational`** (the literal `1r`, `Complex#rect`, `quo`). If Spinel does not
  support them, the replacement is integer pairs `x`, `y` and a small fraction of our own
  (numerator, denominator), or elimination without division (multiply rows instead of
  dividing) and divide only at the end.
- **`String#to_sym`** at run time (dynamic symbols). Replacement: string keys (−5 %), or names
  converted to numbers.
- **Recursion** in `substitute_pivots` (gone since 2026-12-12: an explicit stack), `return nil` from an `each` block (non-local return), `Struct`, `Hash.new(0)`,
  `filter_map`, `transform_values!`, `delete_if`.
- **Size of numbers:** nothing comes anywhere near 2⁶³. On the real input the largest
  numerator in the rows of the final version is 954,661 and the largest denominator is 8.
  After full substitution it is 43,578 and 2, in the naive version 97,873 and 4. Input
  coordinates are up to ~2·10⁴, offsets up to ~400. Only artificially long chains of huge
  offsets would hit big numbers. Ruby would switch to `Bignum`; Spinel by default would raise
  an exception.

## Inconsistencies

- `README.md` still lists day 7 among the days that "trust the input format (not validated
  yet)". Since 2026-12-12 day 7 raises `ArgumentError` on any line that is not one of the three
  kinds. (README is outside this change; to be fixed there.)
- The puzzle claims that names are unique. The input does not satisfy that (see Task).
- Part 1 in Rust treats a midpoint with half coordinates as "unknown"; part 2 in Rust and the
  whole Ruby solution compute exact fractions. On the real input this does not change the
  result.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another)
are in [`docs/benchmarks.md`](../../docs/benchmarks.md), including the comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel without changes and the binary gives the same
answers as CRuby (on the real input and the examples). The concerns in the section above
therefore did not materialise for this code. Measurements of CRuby + YJIT vs. Spinel:
[`spinel.md`](spinel.md).

## Readability and robustness revision (2026-12-12)

Decision of 2026-12-12: readability and robustness mostly outweigh speed, and a `*_fast` twin
stays only for a substantial measured gain. Day 7 had two robustness holes, both fixed; there is
no `_fast` variant.

**1. Strict parsing.** The old parser split each line into words and read them by position:
`"A is between B"` silently became `A = B` (`others.first == others.last`), and `"A is foo"`
raised `NoMethodError` from `point(nil)`. Now each line is matched whole against one of three
anchored patterns (`AT`, `OFFSET`, `BETWEEN`, each `\A…\z`; the idea is the same as in other
people's Ruby solutions we compared with), and anything else raises
`ArgumentError, "unknown line: ..."`. Lines are stripped first, so `\r\n`, blank lines and
trailing spaces still work. Names are `\w+` (the tests use `A1000`); an offset accepts an
optional sign (`+0,-0` still works). `terms` still adds coefficients per name, so repeated
names and self-references (`A is between A and B`, `Y is +1,+0 from Y`) keep working; a plain
hash literal `{ name => 2, first => -1, second => -1 }` would silently lose them. Every line
of the real input and of both examples matches the three patterns (checked with `grep`).

Cost: parsing 721 → 822 µs, i.e. **+14 %** (and +9 % in a second run), measured in one process
against the old code. The old doc said `split` beat regexes; it still does, by ~0.1 ms on the
whole input. We accept that for a parser that rejects what it does not understand.

**2. No recursion limit.** `substitute_pivots` now keeps an explicit stack of rows waiting
for an update:

```ruby
def substitute_pivots(row, rows, own = nil)
  stack = [[row, own]]
  until stack.empty?
    current, pivot = stack.last
    stale = current.terms.keys.find { |name| name != pivot && rows.key?(name) }
    if stale
      stack.push([rows[stale], stale]) # update that row first
    else
      stack.pop # `current` mentions free names only: substitute it where it was found
      cancel(stack.last.first, pivot, current) unless stack.empty?
    end
  end
end
```

It does exactly what the recursion did (the same rows are updated in place, in the same order,
so the "path compression" stays). It cannot loop: a pivot row only ever mentions pivots that
were added *after* it (it was reduced against all older ones when it was added, and an update
replaces newer pivots by free names), so following "row → pivot in it → that pivot's row"
always moves forward in time.

Considered and rejected: a **fixed pivot order** (always the smallest name, as in one external
solution): back substitution then becomes a simple monotone loop, but it gives up the ±1 pivot
(the doc above measured 2.45 vs 1.54 ms for first-name pivots) and, without the in-place
update, walks a long chain again for every equation that touches it (0.74 s vs 0.010 s in the
worst case above). The explicit stack keeps both.

Measurements, in one process (old and new code loaded side by side, benchmark-ips, YJIT),
**provisional: load average 8–14, other agents running**:

| | before | after | |
|---|---|---|---|
| parsing only (`equations`) | 721 µs | 822 µs | +14 % (strict regexes) |
| `part_two` | 1.51 ms | 1.89 ms | 1.25× (parse + stack) |
| `part_one` | 1.55 ms | 1.92 ms | 1.24× |
| worst case: reversed chain of 1,000 + 2,000 midpoints on its far end | 4.5 ms | 7.4 ms | 1.65× |
| the same with 2,000 + 4,000 | 12.6 ms | 14.6 ms | |
| the same with 4,000 + 8,000 | `SystemStackError` | 37 ms | still about linear |
| reversed chain of 3,000 | 4.35 ms | 4.82 ms | |
| reversed chain of 10,000 / 100,000 | `SystemStackError` | works (100,000: 0.35 s CRuby, 0.57 s Spinel, whole process) | |

The first stack version found the next stale name with `each_key.find`, which allocates an
`Enumerator` per step: 1.45× slower than the recursion. `keys.find` brought it to ~1.2× on the real input. On the worst-case shape the stack is 1.65×
slower than the recursion at 1,000 links (every midpoint pushes and pops the already updated
end row, one small array each); still linear, and the recursion cannot run it at 4,000 links.
Trying the patterns in order of frequency (345 `between`, 325 offsets, 120 `at` lines) saved
~2 % of parsing (802 vs 822 µs), within noise, so the patterns stay in the natural order.
`rake 'bench[7]'` right after: part 1 1.94 ms, part 2 2.05 ms, naive 28.4 / 26.6 ms.

Lines: `day07.rb` 145 → 155 (patterns + the stack; `point` is gone), tests 157 → 168.

**Spinel (2026-12-12):** the changed file compiles; the binary gives the same answers as CRuby
on the real input and both examples, raises `ArgumentError` on a malformed line, and solves a
reversed chain of 100,000 links. The recursion caveat in the Spinel section is gone.
