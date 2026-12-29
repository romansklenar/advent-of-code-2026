# Day 2: Fulminating Farmland (Python)

Solution: [`aoc/day02.py`](../aoc/day02.py) · tests: [`tests/test_day02.py`](../tests/test_day02.py) · other
languages: [Rust](../../rust/docs/day02.md), [Go](../../go/docs/day02.md), [Swift](../../swift/docs/day02.md),
[Kotlin](../../kotlin/docs/day02.md), [Elixir](../../elixir/docs/day02.md), [Elm](../../elm/docs/day02.md),
[Ruby](../../ruby/docs/day02.md), [Rattle](../../rattle/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Waypoints along a line repeat six colours, `r o y g b v`, and a robot starts on a red one. The input is a program of
colour letters. Each sends the robot forward to the next waypoint of that colour: 1 to 5 waypoints, or a full lap of 6
for the colour it stands on. Part one: the total distance. Part two: the same letters in another order, in which the
robot always takes the remaining instruction that moves it furthest; the total distance again.

The contract is the one every port shares:

- space, tab, `\n`, `\r` and form feed are skipped anywhere, so the final newline is no instruction;
- an empty program travels 0 in both parts (an empty sum);
- any other character is `Malformed`, also a capital letter, a vertical tab or a no-break space.

## Solution

**Part one**

- **Naive:** goes from waypoint to waypoint until the colour matches. The number of the last waypoint is the distance.
- **Reference:** a colour is its index in `"roygbv"`; adds up `(target − colour − 1) mod 6 + 1` over neighbouring
  instructions, with red put before the first. O(n).

**Part two**

- **Naive:** simulates the rule. Before each move it starts a whole lap ahead and comes back until it finds a waypoint
  whose colour is still among the instructions. The six colours lie at six different distances, so there are no ties. A
  `Counter` holds the instructions left, so this is O(n), at most six looks per move, and no input has to be refused.
- **Reference:** a closed form. The robot's own colour is the furthest (6), the colour just behind it the next (5), and
  so on. So the robot uses up red, then steps back through violet, blue, green, yellow and orange, using up each one
  present, and never passes red again. Every move is a lap less the colours it steps back, and those steps add up
  to the way from red back to the last colour used:

  > **6n − s** for n instructions, where s is the largest number of steps back from red (v = 1, b = 2, g = 3, y = 4,
  > o = 5) to a colour in the program, or 0 when there is nothing but red.

  Example: `rybryb` has n = 6 and goes back as far as yellow, 36 − 4 = 32. O(n). For the colour with index c the steps
  back are `-c % 6`, which needs no special case for red (an idea from two [public solutions](community.md)). The other
  ports write the same as `6n − (6 − c)`.

**Best = reference** in both parts: they take microseconds.

The versions share only the parser, which the tests with fixed answers and errors check.

## What Python brought

- **`%` has the sign of the divisor,** so `(target - colour - 1) % 6` and `-number % 6` are right also for steps back,
  where most of the other languages need `mod` or an added 6.
- **`itertools.pairwise`** gives the neighbouring instructions without an index.
- **`max(..., default=0)`** covers the empty program and the one with nothing but red.
- **`colour in program`** searches the string in C and stops at the first hit; probably the reason why part two is so
  much faster than part one (not profiled).
- **`str.translate` with a table of `None`** deletes the white space in one pass. The shared `words` does not fit this
  day: it skips every character up to the space, so also a vertical tab or NUL. `str.split()` would accept still more,
  such as a no-break space.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 126.52 µs | 116.75 µs |
| two | **reference** | 9.51 µs | 11.92 µs |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `make bench DAYS=2`, one run. Python 3.15, JIT off, Apple M4 Pro,
load average 8.0 to 8.1 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 115 µs | 107 µs | 0.11 ms, 0.13 ms |
| **reference** | **69 µs** | **4.4 µs** | 0.09 ms, 0.01 ms |

Variants, two rounds in turns with the reference, load average 7.7 to 8.0:

| Variant | Part | Time | Against the reference |
|---|---|---|---|
| **the reference itself** | one | **70–71 µs** | |
| a table of the 36 distances by pair of letters | one | 56–58 µs | 1.2× faster |
| counting equal pairs with `Counter`, then 36 distances at most | one | 42–43 µs | 1.7× faster |
| **the reference itself** | two | **4.4 µs** | |
| a `Counter` of the colours instead of `in` and `len` | two | 25–26 µs | 5.8× slower |

## Rejected attempts

- **The table of distances and the counted pairs** save 13 to 28 µs, and hide the plain sum of distances.
- **A `Counter` in part two** is closer to the words "over the colour counts" in
  [`algorithms.md`](../../docs/algorithms.md), but the formula needs only the length and which colours are there.

Not tried: `bytes.translate` to get the indices in C, as Ruby does with `tr` and `bytes`.

## Tests

`make test FILTER=day02`: the examples; each single instruction; only red; empty and blank input; white space around and
inside the program; malformed characters; both versions on every program of up to five instructions and on 300 seeded
random programs of few colours, some of them malformed; a program of 100,000 instructions; the accepted answers.

Checked by breaking the code:

- the colours of part two in the opposite order: the examples, single instructions, short and random programs fail;
- a distance of 0 for the same colour: these fail too, and only red, white space, the long program and the accepted
  answers;
- every character up to the space skipped, as `words` does: only the test of malformed programs fails;
- only the newline skipped: the tests of the empty program and of white space fail.
