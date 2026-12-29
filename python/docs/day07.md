# Day 7: Lava Flows (Python)

Solution: [`aoc/day07.py`](../aoc/day07.py) · tests: [`tests/test_day07.py`](../tests/test_day07.py) · other
languages: [Rust](../../rust/docs/day07.md), [Go](../../go/docs/day07.md), [Swift](../../swift/docs/day07.md),
[Kotlin](../../kotlin/docs/day07.md), [Elixir](../../elixir/docs/day07.md), [Elm](../../elm/docs/day07.md),
[Ruby](../../ruby/docs/day07.md), [Rattle](../../rattle/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line places a named location of the plane: at fixed coordinates, at an offset from another location, or exactly
halfway between two others. Part one wants the position of `SHOVEL`, part two that of `X`, as `x,y`.

The puzzle calls the names unique, but the real input describes some locations more than once, and `X` has no line of
its own: it is only a neighbour of another location. So a line is not a definition but an equation, and all of them
are solved together. Errors:

- a line of another form, a name not in the capital letters A to Z, or lines that contradict each other, also far from
  the wanted location or when that one is missing: `Malformed`;
- a location that comes to depend on more than 100 others: `Unsupported` (see Measurements);
- a wanted location that is missing (also in an empty input), not uniquely determined, or not at whole coordinates:
  `NoAnswer`.

## Solution

Every line is a sum that equals zero: `p − Z`, `d + A − Z` or `A + B − 2 Z`. Both axes have the same factors, so one
elimination solves both. A location is uniquely determined exactly when its solution mentions no other location.

- **Naive:** textbook Gauss-Jordan elimination, all in `Fraction`. A newly solved location disappears from all the
  earlier rows at once, so each line goes through all of them. It refuses more than 2000 lines as `Unsupported`. It
  shares only the parser and the final check for whole coordinates with the reference.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). In a new equation every solved
  location is replaced by its solution. If nothing is left, the line said nothing new; if only a point is left, it is
  a contradiction. Otherwise the equation is solved for a location with the factor 1 or −1, or for its first one if
  there is none. Older solutions go stale and are brought up to date, in place, only when one is needed. An explicit
  stack does that, as a chain of stale solutions can be as long as the input.
- **Best = reference:** a part takes less than 10 ms.

## What Python brought

- **A sum is a plain dictionary,** `{"x": 10, "y": 20, "A": 2, "B": -1}`. The point is stored under the names of the
  axes; no location can be called that, as those are in lower case. So the arithmetic has one case, not two.
- **`int | Fraction`:** both types share the operators and even `denominator`, so the same code computes with integers
  until a division needs a fraction. The division itself must be `Fraction(1, factor)`: `/` between two integers would
  give a float.
- **Dictionaries keep the order of insertion,** so the location to solve for is the same in every run.
- **`match` on the words of a line** reads like the three forms of an instruction.
- **Integers are exact.** Long chains of doubling or halving just work, where Rust, Go, Swift, Kotlin and Rattle refuse
  what leaves 64 bits. Ruby is exact too.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 7.21 ms | 6.88 ms |
| two | **reference** | 6.94 ms | 7.10 ms |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `make bench DAYS=7`, one run. Python 3.15, JIT off, Apple M4 Pro,
load average 6.2 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 29.1 ms | 28.8 ms | 29 ms |
| **reference** | **3.48 ms** | **3.36 ms** | 3.5 ms |

Variants of part one, in turns with the reference, three rounds, load average 6.4 to 6.5:

| Variant of the reference | Time | Against the reference |
|---|---|---|
| **the reference itself** | **3.29–3.39 ms** | |
| solved for the first location, whatever its factor | 3.30–3.39 ms | the same |
| everything in `Fraction` | 6.05–6.29 ms | 1.8× slower |
| `split()` and `int()` instead of `lines_of_words` and `to_number` | 2.83–3.08 ms | 1.1× faster |
| parsing alone | 0.86–0.89 ms | |

On a made-up input the reference stays about linear: a chain of n offsets in the order that leaves every solution stale
(each mentions the location solved next), then n times the same true line about its two ends. Best of five calls, load
average 10 to 11:

| n | naive | reference |
|---|---|---|
| 900 | 1.34 s | 4.3 ms |
| 10 000 | refuses | 49 ms |
| 20 000 | refuses | 104 ms |
| 40 000 | refuses | 203 ms |

**Dense systems.** When most lines are `between` two random locations, every solution mentions many others, and the
numerators and denominators grow, as nothing limits them. Without a limit 400 such lines took 1.3 s and 800 lines 17.5 s
(at most 75 and 153 locations in one equation). So the reference refuses beyond 100, at once in these cases. The real
input stays far below. The ports with 64-bit fractions refuse such systems when a number no longer fits.

## Rejected attempts

- **Everything in `Fraction`** would need no mixed type, but each operation makes a new object and reduces it.
- **Solving for the first location** saves one line and is as fast here. The ±1 rule stays: it is the shared algorithm.
- **`split()` and `int()`** accept more than the shared contract, for a gain of about a tenth.

Not tried: integer rows with a common denominator, which would avoid `Fraction` but not read as well.

## Tests

`make test FILTER=day07`: both examples (`07-2.txt` is our own; the puzzle has none for part two); lines read
backwards; locations that refer to each other, also with thirds; halves on the way and as a result; a location twice
in a line; missing and undetermined locations; repeated lines that agree or contradict each other; blanks, `\r\n` and
signs; malformed lines; numbers beyond 64 bits; dense systems below and beyond the limit; chains of 10 000 links forwards, in the stale order above, shuffled, with
the repeated line and with a false one (reference only); 1500 seeded random maps, some with a false line, on which both
versions agree and any answer without a false line must be the place the lines were made from; the accepted answers.

Checked by breaking the code:

- the wanted location's solution is not brought up to date: the examples, the random maps and others fail;
- stale solutions are used as they are: the examples, cycles, long chains, random maps and others fail;
- no check that the location is determined: the test of undetermined locations and the random maps fail;
- contradictions are ignored: the tests of repeated lines, long chains, the random maps and others fail;
- a limit of 100 on the depth of the stack: only the test of long chains fails;
- y is not checked for whole numbers: only the test of halves fails (at first none did, so a case was added).
