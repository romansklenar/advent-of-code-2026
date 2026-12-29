# Day 11: Sprawling Warehouse (Python)

Solution: [`aoc/day11.py`](../aoc/day11.py) · tests: [`tests/test_day11.py`](../tests/test_day11.py) · other
languages: [Rust](../../rust/docs/day11.md), [Go](../../go/docs/day11.md), [Swift](../../swift/docs/day11.md),
[Kotlin](../../kotlin/docs/day11.md), [Elixir](../../elixir/docs/day11.md), [Elm](../../elm/docs/day11.md),
[Ruby](../../ruby/docs/day11.md), [Rattle](../../rattle/docs/day11.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a program for a machine with one register. Each line adds a constant to it (`acc = acc + X`) or subtracts it
from a constant (`acc = X - acc`), and may end with a strict condition (`if acc < Y` or `if acc > Y`); when that is
false, the line does nothing. Part one: the register after the program, started at 2026. Part two: how many integers,
negative ones too, the program turns into 2026.

- An empty program changes nothing: 2026, and one start.
- No start at all is an answer, 0, so this day has no `NoAnswer`.
- Any other line, or a number that is not an integer, is `Malformed`. The words must be separated (`acc=acc+5` is
  malformed); a plus sign (`acc + +5`) is allowed, as `to_number` reads numbers that way everywhere in this port.
- The reference never raises `Unsupported`.

## Solution

**Part one** runs the program. That is already the plain simulation, so there is no naive twin; the tests compare it with
results worked out by hand and with a second small machine that has no parser.

**Part two.** On each side of its condition a line shifts or mirrors the values, so it leads at most two values into one.
The number of starts is therefore finite, but it can double with every line.

- **Naive:** goes backwards from the set {2026}. Before a line there were the values it leaves alone, and the shifted or
  mirrored ones at which it runs. The set is a list of ranges, sorted and joined after every line; the answer is its
  size. It solves the real input too. Every condition can double the ranges, so it gives up (`Unsupported`) beyond
  200 000. It shares only the parser with the reference.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). It follows *how many* starts reach
  each value, not which. A line changes the distance from 0 by at most |X|, so only starts within 2026 + Σ|X| of 0 can
  end at 2026; at first each of them counts once. The counts are a step function, kept as an unsorted list of changes
  `(at, by)`: "from `at` upwards, `by` more". For each line:
  - a condition cuts the function in two. Each side must be 0 beyond the cut, so one more change at the cut makes up what
    is missing, with opposite signs on the two sides;
  - where the line runs, an addition shifts the changes, and a mirror also turns a rise into a drop.

  The answer is the sum of the changes at or below 2026. A condition adds at most two changes, so this is O(n²) for n
  lines, however scattered the starts are.
- **Best = reference:** both parts take far less than 10 ms.

## What Python brought

- **`match` on a list of words is the grammar.** `["acc", "=", "acc", "+", number, *condition]` checks the fixed words and
  names the rest; anything else falls through to `Malformed`. There is no index and no check of the length.
- **Integers are exact.** Go, Rust, Swift, Kotlin and Rattle refuse values or a range of starts beyond 64 bits, and Go and
  Rust also the two values at each end of that range. Here `limit + 1` and the sum of all constants need no care, so
  programs with constants of 30 digits just work, as in Ruby.
- **Objects cost more than the algorithm.** A `NamedTuple` for a change made part two about 2.5 times slower than a plain
  pair unpacked in the comprehension (below). The instructions stay a `NamedTuple`, as there is only one per line.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 319.48 µs | 289.67 µs |
| two | **reference** | 2.37 ms | 2.14 ms |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `make bench DAYS=11` and `bench --one`. Python 3.15, JIT off, Apple
M4 Pro, load average 8 to 11 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | none | 104–114 ms | 102–105 ms |
| **reference** | **149–150 µs** | **1.27–1.45 ms** | 0.2 ms, 1.4–1.8 ms |

Some of these runs did not become steady within 20 s. Part one is nearly all parsing: the parser alone took
160–178 µs in two runs under slightly more load.

Variants of part two, each run in turns with a reference, two rounds:

| Variant | Time | Reference in the same rounds |
|---|---|---|
| a `NamedTuple` for each change | 3.44–3.49 ms | 1.35–1.45 ms |
| a separate comprehension for shift and for mirror | 1.31 ms | 1.35–1.45 ms |
| changes at the same value joined in a `defaultdict` | 2.25–2.38 ms | 1.14–1.16 ms (the variant above) |

## Rejected attempts

- **A `NamedTuple` for each change** was the first version. `change.at` reads well, but `for at, by in changes` reads as
  well and creates no object of a Python class.
- **Two comprehensions,** one for a shift and one for a mirror, gain some 5 %, for a longer loop.
- **Joining changes at the same value** makes the list shorter, but the dictionary costs more than it saves.
- **Going backwards as the reference** is some 80 times slower on the real input, as the starts break up into very many
  ranges. It stays as the naive version.

Not tried: changing one list in place.

## Tests

`make test FILTER=day11`: the example; the empty program; part one by hand; strict conditions; single lines with zero, one
and two starts; programs that double the starts up to 2⁶⁰, where the naive version may refuse, and its limit; blanks,
`\r\n` and signs; 28 malformed lines, alone and inside a program; numbers beyond 64 bits; 300 seeded random programs
against running every start that could matter (0 to 4 starts all occur); 200 longer ones, with constants up to 10²⁰, on
which both versions agree; the accepted answers.

Checked by breaking the code:

- a mirror without its `+ 1`, or a `>` cut at `limit` in the reference: the example, the single lines and both random
  tests fail, among others;
- a `>` that accepts equality in the naive version: the same tests fail;
- a `<` that accepts equality in part one: the tests by hand and the random programs fail, but neither the example nor the
  accepted answer.
