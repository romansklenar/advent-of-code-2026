# Day 11: Sprawling Warehouse (Elixir)

Solution: [`day11.ex`](../lib/aoc/day11.ex) · tests: [`day11_test.exs`](../test/aoc/day11_test.exs) · other languages:
[Rust](../../rust/docs/day11.md), [Go](../../go/docs/day11.md), [Swift](../../swift/docs/day11.md),
[Kotlin](../../kotlin/docs/day11.md), [Python](../../python/docs/day11.md), [Elm](../../elm/docs/day11.md),
[Ruby](../../ruby/docs/day11.md), [Rattle](../../rattle/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a machine with one register. Each line adds a constant to it (`acc = acc + X`) or subtracts
it from a constant (`acc = X - acc`), and may end with a strict condition (`if acc < Y` or `if acc > Y`); when that is
false, the line does nothing. Part one: the result when the register starts at 2026. Part two: how many integers,
negative ones too, the program turns into 2026.

- An empty program changes nothing: 2026, and one start.
- No start at all is an answer, 0, so this day has no `:no_answer`.
- Any other line is `:malformed`. Every byte up to the space separates words, blank lines are skipped, and a number may
  have a plus sign (`acc = acc + +5`), as in Swift and Kotlin.

**Difference from the other ports:** integers are exact, so nothing is refused for its size: not a constant, a value on
the way, the range of possible starts or their number. The ports with 64-bit integers report an error in such cases, and
differ at the ends of the range (see [`algorithms.md`](../../docs/algorithms.md)); Ruby is exact too. The reference is
`:unsupported` only beyond the virtual machine's own limit of over a million digits.

## Solution

**Part one** runs the program. That is already the plain simulation, so there is no naive version.

**Part two.**

- **Naive:** goes backwards from the range 2026 to 2026. The values wanted before a line are those that it changes into
  a wanted one, and the wanted ones that it leaves alone. They are a list of disjoint ranges, sorted and joined after
  every line; the answer is their total size. It solves the real input. As every condition can double the ranges, it
  refuses to go on with more than 200 000 (`:unsupported`). It shares only the parser with the reference.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A line changes the distance from 0
  by at most |X|, so only starts within `reach` = 2026 + Σ|X| can end at 2026. All of them run at once, and only *how
  many* reach each value is known, not which. That is a step function, kept as an unsorted list of changes
  `{value, by}`: from `value` upwards, `by` more starts. For each line:
  - a condition cuts the function in two. Each part must be 0 beyond the cut, so both get one more change there, with
    opposite signs;
  - where the line runs, an addition shifts the changes. A mirror also turns a rise at `value` into a drop just above
    the image of `value`.

  The answer is the sum of the changes at or below 2026. A condition adds at most two changes, so this is O(n²) for n
  lines, however large the numbers and however scattered the starts are.
- **Best = reference:** both parts take less than a millisecond.

## What Elixir and the BEAM brought

- **Exact integers remove a whole class of cases.** There is no check of `reach`, no special case for `Y + 1` at the end
  of a range and no overflow on the way. A program of 100 lines with 2¹⁰⁰ starts is an ordinary test.
- **The grammar is the pattern.** `["acc", "=", x, "-", "acc" | condition]` is the line as the puzzle writes it, and a
  last clause catches all others as malformed. No index and no check of the number of words.
- **Tagged tuples** such as `{:below, limit}` with one function clause each take the place of an enum.
- **`Enum.split_with/2` and `Enum.sum_by/2`** say what a cut does. Each is a pass of its own over the list, which costs
  time (below).
- **Lists share their tail:** `run ++ rest` copies only the changes that the line has moved anyway.

## Measurements

One warm call on the real input, parsing included, `make bench DAYS=11`, two runs. Elixir 1.20, Erlang/OTP 29, Apple
M4 Pro, load average 9 to 10 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | none | 38 ms | 42 ms |
| **reference** | **63–72 µs** | **330–331 µs** | 1.8–1.9 ms, 1.9–2.5 ms |

The first call includes loading the code. After parsing, part one is one addition or subtraction per line, so parsing is
probably most of its time (a guess from the code, not profiled).

## Rejected attempts

Variants of part two, in two rounds in turns with the reference, at a load average of 10 to 12. The rounds were noisy:
one run of the reference did not become steady, and another got only 0.63 of a processor.

| Variant | Time |
|---|---|
| **the reference itself** | 384 and 548 µs |
| splitting, adding up and moving in one recursive pass | 221–251 µs |
| joining changes at the same value in a map after every condition | 910–932 µs |

- **One pass** is about 1.5 to 2.5× faster, but needs ten more clauses with up to seven arguments. The reference is
  below the millisecond from which a best variant is worth its code.
- **Joining changes** was meant to shorten the list. Building the map probably costs more than that saves (a guess, not
  profiled).

Not tried: a parser on bytes without lists of words.

## Tests

`make test FILTER=day11`: the example; the empty program; strict conditions in part one; single lines with zero, one and
two starts; numbers and conditions far beyond 64 bits; conditions that every start or no start fulfils; lines that each
double the starts, up to 2¹⁰⁰, as one range or as ranges that never touch; the naive version's limit; blanks, `\r\n`
and signs; malformed lines and invalid UTF-8; 300 seeded random programs near 2026 against a separate machine in the
test that runs every start (0 to 4 starts all occur); 300 longer ones with constants up to 10⁴⁰, on which both versions
agree; the accepted answers.

Checked by breaking the code:

- a mirror without its `+ 1`, or a `>` condition cut one too low: the example, the single lines, the random programs
  near 2026 and the accepted answers fail;
- `<` that accepts equality: in part one only the test of strict conditions fails, in the naive version the single lines
  and the random programs near 2026;
- a `reach` without the 2026: the empty program, the single lines and the random programs fail, but not the accepted
  answers;
- the naive version joins the wrong ranges: the doubling lines, the limit and the random programs near 2026 fail.
