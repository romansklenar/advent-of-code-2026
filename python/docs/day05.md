# Day 5: Rhythmic Factory (Python)

Solution: [`aoc/day05.py`](../aoc/day05.py) · tests: [`tests/test_day05.py`](../tests/test_day05.py) · other
languages: [Rust](../../rust/docs/day05.md), [Go](../../go/docs/day05.md), [Swift](../../swift/docs/day05.md),
[Kotlin](../../kotlin/docs/day05.md), [Elixir](../../elixir/docs/day05.md), [Elm](../../elm/docs/day05.md),
[Ruby](../../ruby/docs/day05.md), [Rattle](../../rattle/docs/day05.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A display starts at 0. The input is a row of buttons that change it: append digits (they replace a displayed 0),
multiply, divide rounding down, replace some digits by others, read the octal form as a decimal number, delete the last
digit. Part one: the sum of the distinct numbers reachable in at most three presses, 0 included. Part two: the same for
any number of presses on a display of four digits, where a press with a longer result does nothing.

Rules the puzzle leaves open, as in the other ports:

- blanks separate the buttons; without buttons only 0 is reachable, so both parts give 0;
- an operand is a run of digits. Its leading zeros count where it is appended, searched for or inserted;
- a replacement goes from left to right without overlaps, and leading zeros of any result vanish;
- the four digits are those of the number, so a replacement that gives `00007` fits;
- an unknown button, a missing operand, a sign and a division by zero are `Malformed`.

Two limits, both `Unsupported`:

- a replacement that lengthens the number to more than 10,000 digits, leading zeros included, in both parts. This rule
  is only here; the other ports refuse most such operands, as they do not fit 64 bits;
- more than a million different numbers after one press in part one, as in Kotlin. Without it the numbers grow with the
  cube of the buttons: 160 of them took 633 MB.

## Solution

- **Naive:** presses the labels on the display as text. Part one tries every sequence of three presses, part two searches
  with a stack and a set of texts. It refuses more than 50 buttons or a label over 20 characters. Shared with the
  reference are the splitting into words and the check of the input; tests with sums worked out by hand cover those.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). The parser turns each button into a
  function from number to number, used by both parts. Part one expands three levels with a `set` and presses only on
  numbers that are new. Part two is a breadth-first search over 0 to 9999 with a list of flags: O(V · b) for V reachable
  numbers and b buttons.
- **Best = reference:** part two takes less than 10 ms.

One search for both parts would be wrong. Part one has no limit: `[60000] [/30000]` reaches 2 through a number of five
digits. A search with the limit still passes the example.

## What Python brought

- **A button is a closure.** `lambda shown: shown * factor` needs neither a class nor a second dispatch on the kind, and is
  faster than `match` on tuples (below).
- **`str.replace` is the rule of the puzzle:** left to right, no overlaps. `f"{shown:o}"` and `int` are the octal button.
- **A `for` loop over a list that grows is the queue** of the search, and at the end the list holds the reachable numbers.
- **Integers are exact.** Go, Swift, Kotlin, Rust and Rattle refuse operands, and in part one results, beyond 64 bits;
  here, as in Ruby, they just work. Part two needs no care either: the product is computed and then found too big.
- **What exactness costs:** nothing stops a number from growing. Appending and multiplying only add the lengths up, but
  replacing `1` by a run of 100,000 ones multiplies them, and the third press would need 10¹⁰ digits. Hence the
  limit above, tested before the text is built.
- **Trap: `to_number` accepts a sign,** so `require_only` checks the digits first.

## Measurements

One warm call on the real input, parsing included, on the quiet benchmark VM (Intel Xeon 2.80 GHz, 2026-12-29, load average
1.0), in the same run as every other language ([`benchmarks.md`](../../docs/benchmarks.md)):

| Part | Version | Python 3.15.3 | with its JIT |
|---|---|---|---|
| one | **reference** | 40.59 µs | 40.31 µs |
| two | **reference** | 12.03 ms | 10.97 ms |

**While developing,** on a faster machine that did other work too, to compare the versions with each other:

One warm call on the real input, parsing included, `make bench DAYS=5`, one run. Python 3.15, JIT off, Apple M4 Pro,
load average 7.0 to 7.6 (other work running), so **provisional**:

| Version | Part one | Part two | First call (one / two) |
|---|---|---|---|
| naive | 387 µs | 12.8 ms | 0.43 ms / 12.9 ms |
| **reference** | **20.6 µs** | **5.9 ms** | 0.05 ms / 6.4 ms |

Variants of part two, run in turns with the reference, two rounds, load average 7.4 to 7.9:

| Variant of the reference | Time | Against the reference |
|---|---|---|
| **the reference itself** | **5.9 ms** | |
| a `set` instead of the list of flags | 6.4–6.5 ms | 1.1× slower |
| whole levels as sets, as in part one | 7.4–7.5 ms | 1.3× slower |
| buttons as tuples, one `press` with `match` | 8.1–8.2 ms | 1.4× slower |

Long numbers, one cold call each, load average 5.6 to 8.1: operands of 100,000 digits took at most 0.32 s, and a
replacement just at the limit 0.12 s in part two. In part one with a million digits, a long division took 2.9 s, the octal
reading 4.1 s and two replacements 5.7 s.

## Rejected attempts

- **A `set` of seen numbers** saves the line that marks 0, but is slower, and the flags are the shared algorithm.
- **Levels as sets in part two** would let both parts share their loop, with the limit as a parameter. Slower too.
- **`match` on tuples** reads well, but decides again at every press what kind of button it is.

Not tried: replacing digits by arithmetic, as in Ruby's best variant, and a table of results per button. At under 10 ms
there is no reason for a best variant.

## Tests

`make test FILTER=day05`: the example; every kind of button with the reached numbers spelled out, also on a displayed 0;
replacements of several digits; leading zeros of operands and of results; the display limit, and part one without it;
blanks and no buttons; malformed buttons; numbers beyond 64 bits; operands of 20,000 digits, also with a replacement that
does not lengthen them; replacements at and beyond the limit; too many numbers in part one; 1,000 seeded random rows of buttons on which the versions
agree and which reach both answers and `Malformed`; the accepted answers.

Checked by breaking the reference:

- the display limit in part one too: nine tests fail, but neither the example nor the accepted answers;
- leading zeros of an appended operand lost: the test for them and the random rows fail;
- signs accepted: the malformed buttons fail;
- 9999 itself refused in part two: four tests fail, among them the example;
- no limit on a replacement: its own test fails.
