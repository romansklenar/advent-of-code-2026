# Day 7: Lava Flows

Solution: [`src/bin/07.rs`](../src/bin/07.rs) · benchmark: [`benches/day07.rs`](../benches/day07.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Part 1

**Task:** the input is a list of named points in the plane (the names are capital letters). Each
line describes one point in one of three ways: by fixed coordinates, by an offset `(dx, dy)` from
another point, or as the exact midpoint between two other points. Find the coordinates of point
`SHOVEL`. The input has many lines that have nothing to do with the point we are looking for. The
example from the puzzle (8 lines) gives `10185,13797`.

### Finding: names repeat

The puzzle says every point has a unique name, but **our input does not satisfy this**: 790
lines define 590 distinct names and 192 of them are defined more than once (184 names twice,
8 names three times). The alternative rules for one name do not contradict each other (on our
input); they only describe it by a different route. Furthermore, 301 names are referenced that
have no rule at all, so some points cannot be determined at all (only 236 of the 590 defined
names get resolved), and the rules can form cycles (`B` from `C`, `C` from `B`).

**Why the first version gave no answer:** the first `parse_rules` stored the rules in a map
`name → rule` and, following the puzzle ("names are unique"), returned `None` as soon as a name
appeared a second time (`if rules.insert(name, rule).is_some() { return None; }`). On the real
input `part_one` therefore printed no answer; the recursion itself never failed, it never even
ran. Diagnosis:
1. an independent computation in Python with exact fractions gave the same answer;
2. `uniq -d` on the names showed 192 repeated names;
3. forward propagation in Python confirmed that no two rules contradict each other.

Instead of allowing duplicates in the recursion we switched to fixed-point propagation. Reason: a
memoised DFS (recursion with memory) can, in a cycle, store "unknown" for a name that is currently
being computed, i.e. only *temporarily*, and that then holds permanently, even though another
alternative would determine it. Fixed-point propagation does not have this problem and also
naturally checks that the alternatives do not contradict each other.

Additional check (in Python): recursion with one rule per name, where "first wins" or "last wins",
would happen to give the same, correct answer on *our* input. In general, though, this cannot be
relied on.

### Algorithm (naive: fixed-point propagation)

`resolve_all`: repeat passes over all rules. A rule whose inputs are already known determines its
target (if it is not known yet). Stop when a pass learns nothing new. At the end every rule with
known inputs is evaluated again and compared with the stored value: contradiction → `None`. A
midpoint whose coordinates are not integers (odd sum) counts as "unknown", not as a contradiction.
Neither the order of the lines nor cycles matter.

On our input the loop needs **13 passes** (12 that learn something, and a last one that only
confirms nothing changes). Complexity O(passes × rules), each rule = 1–3 lookups in a
`HashMap<&str, _>` (hashing a string with SipHash).

### Algorithm (final: dependency-driven worklist)

1. **Parsing + interning** (`Rules::parse`): each name gets a number (ID) 0, 1, 2, … at its first
   occurrence. The rules then contain only numbers (`Op::Offset(delta, u32)`,
   `Op::Between(u32, u32)`) and the point values live in a `Vec<Option<Point>>` indexed by ID.
   Hashing happens only once per occurrence of a name during parsing, not on every read.
2. **Dependency list in CSR** (compressed sparse rows): for each name, the list of rules that read
   it, stored in two flat vectors (`start`, `users`) instead of a `Vec<Vec<_>>`.
3. **Counters** (`waiting`): each rule knows how many of its inputs are still unknown (0, 1 or 2;
   `between X and X` has 2 and appears twice in the list for `X`).
4. Rules with counter 0 (`at`) are evaluated immediately. When a name becomes known for the first
   time, it goes onto a stack. For a name from the stack, the counter of every rule that reads it
   is decremented; a rule with counter 0 is evaluated.
5. **The contradiction check is free:** each rule is evaluated *exactly once*, and only when all
   its inputs are known, i.e. with final values (a known name never changes). If the target is
   already known, the result is only compared. That is why a rule whose target is already known is
   still evaluated, and why we must not stop at `SHOVEL`: a contradiction anywhere else must give
   `None` just as in the naive version.

**Why it gives the same result as the naive version:** if there is no contradiction, both methods
compute the smallest "closed" set of known points, and each value is derived from values that both
methods assign identically (by induction on the order of derivation). If there is a
contradiction, both find it. This is our reasoning, checked by a test on 2,000 random inputs (see
Tests), not a formal proof.

**Complexity:** O(lines + references) instead of O(passes × lines); each rule is evaluated once,
each reference visited once. Memory O(names + rules).

### Optimisations and why

Criterion times (µs) on the real input. **Measured while the machine was under parallel load**
(load average ~8, other agents running), so absolute numbers vary by up to ~20 % between runs
(the same code gave `parse` 52 µs once and 68 µs another time). That is why for each run we also
give `parse_naive`, which did not change, as a control: the ratio `parse / parse_naive` is more
reliable than the absolute number. Steps 2–7 are separate runs; the resolve column was not
re-measured in steps 4–7 (the parser does not affect it).

| Step | parse | parse / parse_naive | resolve | whole `part_one` | What changed |
|---|---|---|---|---|---|
| 1. naive (`part_one_naive`) | 72–75 | 1.00 | 368–381 | 444–483 | `&str` keys, 13 passes |
| 2. interning (SipHash) + the same loop (`resolve_passes`) | 150 | 1.70 | 16.8 | – | `Vec` instead of `HashMap` in resolve |
| 3. worklist (`resolve`) | 150 | 1.70 | **6.0** | 160 | work proportional to references, not passes |
| 4. own fast hasher (Fx) | 115 | 1.60 | – | 129 | cheaper hash of short strings |
| 5. word-based parser (`parse_line_fast`) | 86 | 1.16 | – | 90 | no substring search |
| 6. preallocation (`with_capacity`) | 61 | 0.77 | – | 67 | no reallocation and rehash |
| 7. **final:** name ≤ 8 bytes as a `u64` key | 52 | 0.72 | – | 58 | hash and compare = 1 operation |
| final, one full run (`cargo bench --bench day07`) | 68 | 0.90 | 6.5 | 61 | same code as step 7 |

Steps 4 and 7 are within noise in the table (the spread of the ratio for the same code is ±0.1),
so we verified them with an **ablation in one run**: three parser variants with the same
word-based parser and preallocation, differing only in the name map, three times in a row (6 s of
measuring):

| Name map | run 1 | run 2 | run 3 |
|---|---|---|---|
| `parse_naive` (control) | 80.8 | 77.6 | 77.7 |
| `HashMap<&str, u32>` (SipHash) | 75.9 | 73.0 | 74.4 |
| `FxHashMap<&str, u32>` | 64.3 | 65.0 | 62.8 |
| **`u64` key + Fx (final)** | **60.4** | **59.1** | **59.6** |

So Fx saves ~11 µs (~15 %), the `u64` key another ~4 µs (~6 %). The order was the same in all
three runs, but the gain from the `u64` key is small (the criterion intervals overlap within
individual runs) and it costs a second map for long names. We kept it; if readability mattered,
it is the first candidate for removal. We deleted the temporary variants from the code after
measuring.

`cargo time 7` (final): **56.8 µs**. A single cold run of `cargo solve 7 --release`: naive 570
µs, final 154–249 µs (cold start, cache, load; a single run is very imprecise).

Why, and what we learnt:
- **Interning (step 2) was the biggest jump in resolve: 370 → 17 µs (~22×).** The naive loop
  hashes a string with SipHash and searches the table on every read; after interning a read is one
  index into a `Vec`. The work moved into parsing, though (72 → 150 µs), where every occurrence of
  a name is hashed (~1,800×: 790 targets + 1,015 references).
- **Worklist (step 3): another ~2.8×.** The naive loop goes through 13 × 790 rules, even though
  almost nothing changes in the later passes. The worklist touches each rule only as many times as
  it has inputs. Compared with step 2 the gain is smaller than "13 passes" would suggest: one pass
  over a `Vec` is cheap and the worklist has its own overhead (building the CSR, counters).
- **After step 3, parsing is ~90 % of the time**, so the next steps target it:
  - **Fx hasher (step 4):** the default `HashMap` uses SipHash, which resists attacks ("hash
    flooding") but is slow on short keys. Fx (after `FxHasher` from rustc) is one rotation, xor
    and multiplication per 8 bytes. We wrote it ourselves (~20 lines) because we did not want to
    add a dependency to `Cargo.toml`. It is now in the library (`src/fx.rs`,
    `advent_of_code::fx::FxHashMap`) and day 5 shares it too. (Since 2026-12-13 `src/fx.rs` only re-exports the `rustc-hash` crate; see `docs/lessons.md`, section 6.) Gain ~15 % (see the ablation; in the
    table of steps most of the difference 150 → 115 µs is due to the machine becoming less busy
    between runs).
  - **Word-based parser (step 5):** `split_once(" is ")` searches for a 4-byte pattern (a general
    substring search algorithm with start-up overhead). The new version splits the line into words
    on spaces and reads numbers byte by byte. Ratio 1.60 → 1.16. It is slightly stricter: names
    must not contain a space, numbers must not have spaces around them (the naive parser trims
    them) and numbers have at most 18 digits. On our input and in the tests this makes no
    difference.
  - **Preallocation (step 6):** the number of lines (counting `\n`, one fast pass) sets the
    capacity of the rules `Vec`; the capacity of the name map is an estimate of 1.5 × lines (we
    have 891 distinct names on 790 lines). Ratio 1.16 → 0.77, more than we expected.
    **Hypothesis:** every growth of the hash table rehashes and moves all existing entries, and the
    input is small enough for this to be a large part of the work. Not verified separately.
  - **`u64` key (step 7):** names ≤ 8 bytes are packed into one `u64` (padded with zeros; we
    assume names contain no zero byte, so two different names cannot give the same key). The hash
    is then one multiplication and the comparison one instruction instead of a string comparison.
    Longer names go into a second map keyed by `&str`, so the solution works for names of any
    length (test with a long name). Gain ~6 % (see the ablation).

Rejected / not tried:
- **`trim_ascii` instead of `trim`** when splitting into lines: 59 µs, ratio to `parse_naive`
  0.78 versus 0.72–0.77 without the change, i.e. within noise → not accepted.
- **Solving "on demand" only from `SHOVEL`** (recursion with memoisation): **not tried**, because
  it changes the meaning: it would not find a contradiction in rules that `SHOVEL` does not depend
  on, whereas the naive version returns `None` on a contradiction anywhere. It is also tricky with
  alternative rules and cycles: when the DFS meets a name that is currently being computed (a
  cycle), it must treat it as "not known yet"; if it remembered it as a permanent "cannot be
  determined", it could reject a name that another alternative can determine. At ~6 µs per resolve
  the gain would be small anyway.
- **Smaller types** (`i32` coordinates, `Op` without a `Point` inside) would save memory, but
  would not show in the time (resolve 6 µs). Not tried.

### Tests

`cargo test --bin 07` (8 tests for part 1; 16 in total with part 2, see below):
- `test_part_one`: the example from the puzzle, both versions;
- `test_intermediate_locations`: intermediate results of the example (`B`, `D`, `C`) and that `G`
  stays unknown (it refers to the undefined `H`);
- `test_repeated_names_and_cycles`: a second (identical) rule for a name and an unsolvable cycle;
- `test_conflicting_rules_are_none`: a contradiction directly at `SHOVEL` and a contradiction at an
  unrelated name;
- `test_odd_midpoint_is_unknown_not_conflict`: a midpoint with half coordinates is "unknown",
  `SHOVEL` is determined by another rule;
- `test_parser_edge_cases`: `\r\n`, empty lines, surrounding spaces, a `+` sign,
  `between X and X`, a reference to itself, a name longer than 8 bytes; malformed lines → `None`;
- `test_part_one_overflow_is_none`: a chain of 11 offsets of 9·10¹⁷ overflows `i64` → `None` in
  both versions (even though `SHOVEL` does not depend on it, just as in part 2; previously a panic
  in a debug build and silent overflow in release). The midpoint of two points near `i64::MAX`
  whose sum overflows gives `None` in both parts and all versions; a smaller midpoint of the same
  shape passes;
- `test_optimised_matches_naive_on_random_inputs`: 2,000 random inputs (xorshift generator shared
  in the library, `advent_of_code::rng::XorShift`, no `rand` dependency). The inputs are generated
  from the "true" position of each point, so alternative rules agree; an undefined name, a cycle,
  occasionally a deliberate contradiction or an odd midpoint are added, and the lines are
  shuffled. The position of **every** name (not just `SHOVEL`) is compared between `resolve_all`,
  `resolve_passes` and `resolve`, and the test checks that both outcomes (`Some` and `None`)
  occurred at least 100× each, so it cannot pass vacuously.

**`i64` overflow (fix after code review):** the offset `x + dx` and the sum `a + b` for the
midpoint are computed with `checked_add`. An overflow anywhere gives `None` for the whole answer
(`evaluate` and `evaluate_op` return `Option<Option<Point>>`: outer `None` = overflow,
`Some(None)` = unknown), just as in part 2. Previously the code panicked in a debug build and
silently overflowed in release.

### Benchmark and profiling

- `cargo bench --bench day07`: measures `parse_naive`, `resolve_naive`, `part_one_naive`,
  `parse`, `resolve_passes`, `resolve` and `part_one` separately. Before measuring it checks that
  all versions give the same result on the real input. For the numbers, see the table.
- `cargo solve 7 --dhat` (report `dhat-heap-07-part1.json`):

  | Version | total | allocations | peak | at the end |
  |---|---|---|---|---|
  | naive | 148,212 B | 19 | 82,704 B | 16 B |
  | final | 113,514 B | 16 | 79,112 B | 16 B |

  Where the bytes come from: **naive** – the `Vec<(&str, Rule)>` grows by doubling (9
  allocations, 114 kB in total; an entry is 56 B) and the `HashMap<&str, Point>` of known points
  grows 8× (34 kB). **Final** – the name map with a preallocated capacity of 1,186 → 2,048 slots
  × 17 B = 34.8 kB; rules 791 × 32 B = 25.3 kB; the `Vec<Option<Point>>` of known points
  891 × 24 B = 21.4 kB; the name list `Vec<&str>` 1,186 × 16 B = 19.0 kB; CSR (`start`, its copy
  `fill`, `users`) 3.6 + 3.6 + 4.1 kB; counters 790 B; the name stack grows in small steps (6
  small allocations, 1 kB). The 16 B at the end is most likely the resulting `String` that
  `part_one` returns (not verified). Bytes dropped only by a quarter: preallocation replaced the
  repeated growth, but because of the capacity estimate the name map is roughly twice as big as
  needed.

### Open questions

- Why did preallocation (step 6) help so much (−25 µs)? The rehashing hypothesis above has not
  been measured separately (e.g. with a rehash counter or a CPU profiler).
- Parsing is ~90 % of the time. Further options (not tried): a single byte-by-byte pass without
  `lines()`, or a more accurate estimate of the number of names (smaller map).
- The puzzle claims the names are unique; the input does not. The solution therefore takes all
  rules and checks that they do not contradict each other; if part 2 relied on a different
  interpretation, this would need revisiting.

### Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (also verified independently in Python with exact fractions;
accepted on adventofcode.com on 2026-12-08).

## Sequential re-measurement

The tables above were produced under load (five agents measured concurrently). On 2026-12-08 we
reran all benchmarks (`cargo bench --bench dayNN`, days 1–8) sequentially, one after another
(load average ≈ 2.5–4.5). Criterion median:

| Measurement | Time |
|---|---|
| `part_one_naive` | 426.8 µs |
| `part_one` | **57.6 µs** |
| parse: naive / final | 70.8 / 51.1 µs |
| resolve: naive / passes over numbers / dependency-driven | 352.1 / 16.3 / 5.78 µs |

The conclusions from the tables above hold; the absolute numbers differ only by a few percent.

### After simplification (2026-12-08)

All eight benchmarks again, sequentially, one after another, with nothing else running (load
average ≈ 2.8–3.6), this time **after simplifying the code** (see "Simplification" at the end).
Both parts, criterion median; the table above stays as history.

| Measurement | Time |
|---|---|
| `part_one_naive` / `part_one` | 491.8 µs / **53.05 µs** |
| parse: naive / final | 71.2 / 47.7 µs |
| resolve: naive / passes / dependencies | 402.1 / 15.42 / 5.15 µs |
| `part_two_naive` / `part_two` | 4,457 µs / **104.2 µs** |
| `solve_linear_naive` / `_ids` / `solve_linear` | 4,487 / 98.0 / 56.0 µs |

## Part 2

**Task:** the same input, but now we look for point `X`. The catch: `X` **has no rule of its
own**. In our input it occurs only once, as an *input* of someone else's rule ("`W` lies between
`C` and `X`"). The method from part 1, which only computes in the direction "from known inputs to
the target", therefore never finds it. The puzzle has no example of its own for part 2, and the
part 1 example does not contain point `X`. The file `data/examples/07-2.txt` is therefore **our
own** example, not taken from the puzzle.

### Finding: a system of equations has to be solved

Each rule is a linear equation in the unknown positions (`x` and `y` separately, with the same
coefficients):

| Rule | Equation |
|---|---|
| `N is at p` | `N = p` |
| `N is d from B` | `N − B = d` |
| `N is between A and B` | `2N − A − B = 0` |

What we tried (in Python with exact fractions, outside the repository):
1. **Forward propagation as in part 1:** 236 known points, `X` is not among them.
2. **Propagation in both directions** (from any two known points of a "between" rule, compute the
   third; offsets backwards too): 294 known points, still no `X`.
3. **Gaussian elimination of the whole system:** 790 equations, 891 unknowns, rank 790 (no
   equation is redundant or contradictory), **615 points are uniquely determined**, `X` among
   them.

Why propagation is not enough is shown directly by our input: for one point (call it `W`) there
are two rules, "`W` lies between `C` and `X`" and "`W` lies between `C` and `T`". We know neither
`W` nor `C`, but subtracting the equations gives `X = T`. `T` can then be determined (also only by
elimination). Only elimination can combine equations like this, not local rules. Our example
`07-2.txt` is built exactly on this.

Unlike part 1, part 2 works with **exact fractions**: the point between `0,0` and `1,0` is
`1/2,0`, not "unknown". In our input one of the 615 determined points has half coordinates. The
result `X` must be an integer, otherwise `part_two` returns `None`. Consequence for an edge case:
the rule "`S` is between `0,0` and `1,0`" together with "`S` is at `7,7`" is a **contradiction**
in part 2 (`None`), whereas in part 1 the odd midpoint is simply ignored. Nothing like this occurs
in the real input (the system is consistent), so the part 1 result does not change. The same goes
for a rule that refers to itself with a non-zero offset (`Z is +1,+1 from Z`): part 1 ignores it,
in part 2 it is the equation `0 = 1,1`, i.e. a contradiction.

Decisions about the meaning (the same for the naive and optimised versions, so they can be
compared):
- a contradiction **anywhere** in the input → `None` (as in part 1), even if it does not concern
  `X`;
- `X` is missing, not uniquely determined, or has fractional coordinates → `None`;
- `i64` overflow (in the fractions and in the integer offsets of the union-find) → `None`, not a
  program crash (on our input the numbers do not exceed ~10⁵ and the denominators 4).

### Fractions: our own `Ratio` type

> **Since 2026-12-13 `Ratio` is `num_rational::Ratio<i64>`** (with the `num-traits` `Checked*`
> traits, so overflow and division by zero still give `None`). The hand-written type below and
> its measurements are kept as history; the comparison with a human-written solution
> (`docs/lessons.md`, section 6) showed that the self-imposed "no new dependencies" rule cost
> ~90 lines here. The timing after the switch is in "Shared code and simplification" at the end.

`Cargo.toml` has no fractions library (the "Solution dependencies" section is empty) and we do not
want to change it, so `Ratio { num, den }` is
written by hand (~90 lines): always in lowest terms, `den > 0`, intermediate computation in
`i128` (the product of two `i64` fits there), and every operation is *checked* (`checked_add`,
`checked_sub`, `checked_mul`, `checked_div` return `None` on overflow or division by zero). Clippy
would flag the names `add`/`sub` as confusing, because they clash with the traits `std::ops::Add`
etc.

### Algorithm (naive: Gauss–Jordan over names)

`solve_linear_naive` is a direct port of the Python verification script:
- an equation = `HashMap<&str, Ratio>` (name → coefficient) + right-hand side `[Ratio; 2]`;
- a new equation is reduced by all existing pivots; if a variable remains, it becomes a new pivot
  (the alphabetically smallest name is taken, so the result does not depend on `HashMap` order),
  the row is divided by its coefficient and **eliminated from all other pivot rows** (hence
  "Jordan": the rows stay in reduced form);
- if `0 = 0` remains, the equation says nothing new; `0 = non-zero` is a contradiction;
- a point is determined exactly when its pivot row contains only itself (all other variables in
  the row are free, so if one remained there, the value would depend on it).

Complexity: O(equations × pivots) just for walking the pivots at each new pivot (790 × ~790), plus
string hashing on every access. Memory O(names + row fill-in).

### Algorithm (final)

1. **Parsing + interning** from part 1 (`Rules::parse`): names are `u32` numbers.
2. **Union-find with offsets** (`Groups`, "weighted union-find") for the `at` and `from` rules.
   These rules only determine *differences* of positions, as integers: for each name we keep the
   root of its group and an offset `position(v) = position(root) + offset(v)`. A `from` rule merges
   two groups (or checks that the offset within one group matches), an `at` rule gives a group an
   absolute position (an "anchor"). Path compression + union by size → almost O(1) per rule, no
   fractions, no matrix rows. Contradiction (two different offsets or anchors) → `None`.
3. **Only `between` rules become equations**, over the group roots:
   `2·N − A − B = 0` is rewritten as `2·root(N) − root(A) − root(B) = −2·offset(N) + offset(A) + offset(B)`;
   roots with an anchor are constants and move to the right-hand side. On our input: 790 rules
   = 120 `at` + 325 `from` + 345 `between`; the 891 names form 566 groups, 120 of them anchored.
   Elimination therefore solves **345 equations in 446 unknowns** instead of 790 in 891.
4. **Sparse elimination** (`Eliminator`): a row = `Vec<(u32, Ratio)>` sorted by ID, the pivot is
   found via a `Vec<Option<u32>>` (an index, no hashing). Adding an equation does only **forward
   elimination** (the new row is reduced by older pivots; old rows do not change). A pivot row
   thus contains only variables that were not pivots when it was created, i.e. pivots of *newer*
   rows. At the end a single **back substitution** from the newest row to the oldest brings all
   rows to the form "pivot + free variables". Subtracting two sorted rows is one pass, as in merge
   sort.
5. Position of a name = position of its root (anchor, or the result of elimination) + offset.

The intermediate step `solve_linear_ids` is step 4 without steps 2–3: all 790 rules go as
equations straight into `Eliminator`. It serves to measure how much the union-find brought.

On our input: 345 rows, 362 row subtractions while adding and 356 during back substitution; the
subtracted pairs of rows have at most 16 entries combined, and after substitution the rows have
466 entries in total (so almost
no "fill-in"). We obtained these numbers with temporary counters, which we then removed from the
code.

**Complexity:** union-find O(rules · α(n)); elimination O(n³) in the worst case like any Gaussian
elimination (dense fill-in), practically linear in the number of equations on our sparse input.
Memory O(names + rules).

**Why it gives the same result as the naive version:** the set of determined points and their
values are a property of the system of equations, not of the elimination order or the choice of
pivots (a determined point = its unit vector lies in the row space of the matrix). The union-find
only solves part of the equations up front; otherwise it does not change the system. Verified by
a test on 3,000 random inputs (see Tests) and on the real input by comparing the positions of
**all** 615 determined names (an assert in the benchmark).

### Optimisations and why

Criterion times (median) on the real input. **Measured under parallel load** (seven other agents
were running), so numbers from different runs compare poorly. That is why for each step we state
which run it comes from, and we additionally re-measured steps 3 → 4 → 5 with an **ablation in
one run**.

**Progression** (each row is a different run):

| Step | `solve_linear_naive` | `solve_linear_ids` | `solve_linear` | `part_two` | load |
|---|---|---|---|---|---|
| 1. naive (Gauss–Jordan over `&str`) | 5,897 µs | – | – | – | ≈ 17 |
| 2. interning + sparse elimination (`solve_linear_ids`) | 〃 | 368 | – | – | 〃 |
| 3. + union-find for `at`/`from` (`solve_linear`) | 〃 | 〃 | 215 | 376 | 〃 |
| 4. fast paths in `Ratio` (integers, 64-bit gcd) | 4,571 | 144 | 75 | 134 | ≈ 14 |
| 5. reused buffer in `row_sub`, `make_row` with one allocation | 4,433 | 98 | 55 | 113 | ≈ 9 |
| **final, one full run** (`cargo bench --bench day07`) | 4,399 | 95.8 | **54.7** | **110** | ≈ 5–8 |

Steps 1–3 come from one run, but that run was **heavily disturbed**: `parse_naive` measured
107 µs in it versus ~72 µs in a quiet run, and `part_two` (376 µs) does not match the sum of
`parse` + `solve_linear` (53 + 215 µs). The ratios in step 2 (~16×) and step 3 (~1.7×) are
therefore only indicative. The drop of the naive version 5.9 → 4.6 ms between steps 3 and 4 is
also mostly noise; see the ablation below.

**Ablation of steps 4 and 5 in one run** (load ≈ 2–5): a temporary switch in the code reverted
selected parts to their old state; we removed it after measuring. The switch itself costs time in
the hot loop (the final variant with it 66.9 µs, without it 54.7 µs), so only the ratios within
this table are valid:

| Variant | `solve_linear` | `solve_linear_ids` | `solve_linear_naive` |
|---|---|---|---|
| original `Ratio` (gcd always in `u128`) + allocation on every subtraction (= state after step 3) | 176.2 µs | 328.7 µs | 4,624 µs |
| fast paths in `Ratio` + allocation (= step 4) | 83.0 | 162.4 | 4,421 |
| **both (= step 5, final)** | **66.9** | **120.6** | 4,396 |
| only the 64-bit path, no integer shortcut (with buffer) | 75.1 | 140.9 | 4,421 |
| only the integer shortcut, no 64-bit path (with buffer) | 95.3 | 170.2 | 4,463 |

`part_two_naive` (whole, with parsing) in the final run: **4,483 µs**, `part_two` **110 µs**,
i.e. ~41× faster. `cargo time 7`: **107.3 µs** (part 1: 56.9 µs). `part_two` ≈ `parse`
(52 µs) + `solve_linear` (55 µs): half of the time is now parsing, which is shared with part 1.

Why, and what we learnt:
- **Interning + sparse elimination (step 2), roughly ~16×.** At each new pivot the naive version
  walks *all* existing pivot rows (`pivots.values_mut()`) to eliminate the variable from them,
  and every coefficient access is a lookup in a `HashMap` with a string key (SipHash). The final
  elimination does not change old rows at all while adding (forward elimination only) and
  back-substitutes them once at the end; the rows are small sorted `Vec`s.
  (**Hypothesis:** we did not measure separately which of these differences weighs most.)
- **Union-find (step 3), roughly ~1.7×.** 445 of the 790 equations are `at`/`from`, i.e. just
  integer offsets; the union-find solves them without rows and without fractions, and elimination
  then has 345 rows instead of 790.
- **Fast paths in fractions (step 4): ~2.1×** in the ablation (176 → 83 µs). The original `Ratio`
  reduced the fraction after every operation via a gcd in `u128`. We added two shortcuts: (a) a
  denominator of 1 (an integer) is not reduced at all, (b) when both numerator and denominator fit
  in 64 bits, the gcd is computed in `u64`. The ablation shows that (b) helps more: without it
  95 µs, without (a) 75 µs, with both 67 µs.
  **Hypothesis** (not measured separately): the processor cannot divide 128-bit numbers in one
  instruction and calls a library function, whereas 64-bit division is one instruction. The naive
  version shares `Ratio` but sped up by only ~4 % (4,624 → 4,421 µs): `HashMap` work dominates
  there.
- **Buffer (step 5): ~1.24×** in the ablation (83 → 67 µs). Each row subtraction (718×) used to
  allocate a new `Vec`; now it writes into one reused buffer and the result is swapped with the
  row (`std::mem::swap`). `make_row` used to allocate twice (a helper vector + `collect`), now
  once. The naive version uses neither `make_row` nor `row_sub` and did not change in the ablation
  (4,421 → 4,396 µs), so it serves as a control. **Hypothesis:** the gain is the saved allocator
  work; we did not run DHAT before this step, so we have no measurement of how many allocations
  were saved.

Rejected / not tried:
- **Propagation in both directions** instead of elimination (in Python): determines 294 points,
  but not `X` → not enough for this task. Rejected as a *solution*, not because of speed.
- **Preallocating the row list** (`Vec::with_capacity` in `Eliminator`): in two consecutive runs
  (with / without) 56.5 vs 56.5 µs (`solve_linear`), i.e. no measurable difference → not
  accepted. According to DHAT
  it would save 7 reallocations (~32 kB of the total allocations), but it does not affect the
  time.
- **Not tried:** running the forward propagation from part 1 first (it determines 236 points,
  which would remove some of the `between` equations); choosing pivots to minimise fill-in;
  computing in integers instead of `Ratio` (multiplying rows instead of dividing, "fraction-free"
  elimination). At ~55 µs per elimination and ~52 µs for parsing the gain would be small.

### Tests

`cargo test --bin 07` (15 tests in total: 7 for part 1, 8 for part 2):
- `test_part_two`: our own example `07-2.txt` (`X = 10,7`, both versions) and the part 1 example
  (no `X` → `None`);
- `test_part_two_own_example_all_locations`: intermediate results of our own example, including a
  point that requires elimination (two `between` rules that refer to each other: `3P = T + 2C`)
  and a point with a half coordinate (`W = 10, 11/2`);
- `test_part_two_backwards_and_elimination`: `X` only backwards (via `between` and via `from`),
  `X` only by elimination, a half intermediate result with an integer `X`, `X` forwards with
  repeated names and a cycle;
- `test_part_two_none`: `X` undetermined, `X` fractional, a contradiction elsewhere, an odd
  midpoint against `at`, a contradiction detectable only by elimination, a reference to itself
  with a non-zero offset, a malformed line;
- `test_part_two_overflow_is_none`: a chain of 11 offsets of 9·10¹⁷ overflows `i64` → `None` in
  both versions (no panic in a debug build); with 10 offsets it still fits;
- `test_ratio`: reduction, sign, division by zero, overflow, an intermediate result outside `i64`
  that returns to `i64` after reduction (the 128-bit branch);
- `test_part_two_optimised_matches_naive_on_random_inputs`: 3,000 random inputs (the xorshift
  generator from part 1). The inputs are generated from "true" positions, so alternative rules
  agree; "mirror" names are added that often have no rule of their own (they can only be
  determined backwards or by elimination), a cycle with an undefined name, occasionally a
  deliberate contradiction, and the lines are shuffled. The position of **every** name is compared
  between `solve_linear_naive`, `solve_linear_ids` and `solve_linear`. The test checks that both
  outcomes `Some` and `None` occurred at least 300× each (actually 1,530 / 1,470) and that `X` was
  determined at least 100× although the forward propagation from part 1 does not find it
  (actually 904×);
- `test_part_two_matches_part_one_where_both_apply`: where the forward propagation from part 1
  finds a point and the system is consistent, elimination gives the same point (500 random inputs
  from part 1).

### Benchmark and profiling

- `cargo bench --bench day07`: additionally `solve_linear_naive`, `part_two_naive`,
  `solve_linear_ids`, `solve_linear`, `part_two`. Before measuring it checks that `part_two` ==
  `part_two_naive` and that all three solvers give the same position for every name. Without the
  real input (gitignored), part 1 measures the puzzle example `07.txt` and part 2 our example
  `07-2.txt`, because `07.txt` contains no `X` and the check would fail
  (`advent_of_code::bench_input(7, None)` / `bench_input(7, Some(2))`).
- `cargo solve 7 --dhat` (report `dhat-heap-07-part2.json`; we measured the naive version by
  temporarily switching `part_two` to `part_two_naive`):

  | Version | total | blocks | peak | at the end |
  |---|---|---|---|---|
  | naive | 615,432 B | 1,137 | 311,960 B | 16 B |
  | final | 305,120 B | 480 | 193,360 B | 16 B |

  Beware of the block count: `dhat` counts each growth of a `Vec` (`realloc`) as another block in
  place of the original allocation.

  Where the bytes come from: **final** – the list of pivot rows grows by doubling (1 + 7
  reallocations, 65 kB in total, at the peak 512 × 64 B = 32.8 kB); equation rows from `make_row`
  (345 allocations + 114 growths in `row_sub`, 39 kB); two resulting vectors
  `Vec<Option<[Ratio; 2]>>` for 891 names (35.6 kB each: root values from elimination and the
  values of all names); parsing from part 1 (34.8 + 25.3 + 19.0 kB); union-find (`anchor`
  21.4 kB, `offset` 14.3 kB, `parent` and `size` 3.6 kB each); `pivot_of` 7.1 kB. **Naive** – the
  `HashMap` of pivots (198 kB, 9 growths), the rules `Vec` from `parse_rules` (114 kB), 790 small
  `HashMap`s for the equations (111 kB), the resulting `HashMap` (100 kB) and row growth during
  subtraction (92 kB). 16 B remain at the end, as in part 1 (**hypothesis:** the output `String`,
  not verified).

### Independent verification

A Python script with `fractions.Fraction` (run with `python3 -I`, outside the repository) does its
own Gauss–Jordan elimination and additionally checks:
- **substitution back:** all 514 rules whose points are all determined hold exactly;
- **uniqueness:** if we add "`X` is at the answer", the system stays consistent; if we add
  "`X` is at the answer + 1,0", it becomes contradictory;
- **order independence:** after three random shuffles of the rules and with a random choice of
  pivots, the same set of 615 determined points comes out with the same values.

Rust (naive and final versions) and Python give the same answer.

### Open questions

- The puzzle has no example for part 2, so the interpretation ("`X` is the name of a point, the
  system of equations is solved exactly") is ours. It is consistent with `X` appearing in the
  input only once and only as a rule input, and with the system determining `X` uniquely and as
  an integer. Only acceptance of the answer will confirm it.
- **Hypothesis:** the picture of a "big X" in the puzzle has nothing to do with the layout of the
  points. Drawing the 615 determined points as an ASCII picture did not show any X, but we did not
  investigate this thoroughly.
- The different semantics of odd midpoints between part 1 ("unknown") and part 2 (an exact half)
  is deliberate. If the answer turned out to be wrong, this would be the first place to look.
- Half of the `part_two` time is parsing; further speeding up elimination has little impact.

### Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (naive == final; independently verified in Python with exact
fractions; **accepted on adventofcode.com on 2026-12-08**).

## Shared code and overflow fix (code review, 2026-12-08)

- The Fx hasher is in the library (`src/fx.rs`, shared with day 5), so is the xorshift generator
  for tests (`advent_of_code::rng::XorShift`); the benchmark reads its input via
  `advent_of_code::bench_input`.
- Checked addition in part 1 (see "`i64` overflow" above): `evaluate_op` returns
  `Option<Option<Point>>`. Without `#[inline(always)]` on `evaluate`, `evaluate_op`, `offset`
  (now `add`) and `midpoint` the intermediate step `resolve_passes` slowed down 17.5 → 32.3 µs
  (hypothesis: the compiler stopped inlining the function; we did not check the machine code);
  with it, it is faster than before.
- Criterion, original and new code alternating back to back (2 rounds, µs):

  | Measurement | before | after |
  |---|---|---|
  | `parse` | 50.4 / 50.0 | 50.5 / 51.1 |
  | `resolve` (final) | 5.80 / 5.82 | 5.73 / 5.72 |
  | `resolve_passes` | 17.5 / 17.6 | 15.3 / 15.3 |
  | `resolve_naive` | 353 / 351 | 402 / 402 |
  | `part_one` | 56.9 / 56.7 | 57.0 / 57.8 |
  | `part_two` | 107.6 / 106.7 | 107.5 / 108.3 |

  The final `part_one` and `part_two` are within noise (±1–2 %). The naive `resolve_naive` is
  ~14 % slower (overflow check and `?` in the hash-map loop); it is only a reference.

## Simplification (2026-12-08)

Code clean-up without changing the answers (`tests/answers.rs`: 16/16). Criterion against a saved
baseline from the same day (median, µs, nothing else running).

- Removed the duplicate `offset` (identical to `add`); `add` with `#[inline(always)]` stayed (see
  the measurement above). `Op::Between` holds `[u32; 2]`, so `Op::inputs()` returns a slice and
  both loops in `resolve` share it. `Eliminator::reduce` is the single elimination loop for both
  `add` and `solve`; `exact(point)` replaces four `[Ratio::int(..), Ratio::int(..)]`; the 128-bit
  gcd is a function `gcd_u128` next to the 64-bit one. `Rules::id` looks up the maps from parsing
  instead of a linear pass over the names; names already delimited by a space are no longer
  re-checked for a space (only the last name on the line). Tests shuffle lines via
  `rng.shuffle`.
- `parse` 50.6 → 46.8, `resolve` 5.68 → 5.13, `part_one` 57.1 → 52.4, `part_two` 107.1 →
  104.3 µs. `solve_linear_ids` (intermediate step) 96.1 → 98.7 µs (+3 %, shared `reduce`; a
  trial with a sentinel instead of `Option` changed nothing), `solve_linear` 55.5 → 55.9 µs
  (noise).

## Shared code and simplification (2026-12-13)

After the comparison with a human-written solution (`docs/lessons.md`, section 6) the
hand-written `Ratio` was replaced by `num_rational::Ratio<i64>` with the `num-traits` `Checked*`
traits (~90 lines fewer; the overflow and division-by-zero tests pass unchanged), and `src/fx.rs`
now re-exports the `rustc-hash` crate. A/B measurement on 2026-12-13: the commit before the simplification and the simplified code,
built side by side and run alternately (criterion, 1 s warm-up + 3 s, two rounds each; load
6–17 on 12 cores, so only the ratios matter; both rounds agreed within 3 %).

| Measurement | before | after |
|---|---|---|
| `part_one` | 34.3 / 34.1 µs | 33.6 / 33.7 µs |
| `part_two` | 68.6 / 68.0 µs | 146.3 / 149.7 µs |

- `part_one` is unchanged: `rustc-hash` hashes as fast as our copy.
- **`part_two` is 2.2× slower, and we accept that.** `num-rational` reduces every result with a
  generic gcd; our type had two fast paths (whole numbers and a 64-bit gcd), and those were the
  2.1× of step 4 above. The cost is ~80 µs per run, far below anything worth ~90 lines of code.

