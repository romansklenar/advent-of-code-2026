# Day 7: Lava Flows (Elixir)

Solution: [`day07.ex`](../lib/aoc/day07.ex) · tests: [`day07_test.exs`](../test/aoc/day07_test.exs) · other languages:
[Rust](../../rust/docs/day07.md), [Go](../../go/docs/day07.md), [Swift](../../swift/docs/day07.md),
[Kotlin](../../kotlin/docs/day07.md), [Python](../../python/docs/day07.md), [Elm](../../elm/docs/day07.md),
[Ruby](../../ruby/docs/day07.md), [Rattle](../../rattle/docs/day07.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

Each line places a named location: at fixed coordinates, at an offset from another location, or exactly halfway between
two others. Part one wants the position of `SHOVEL`, part two that of `X`, as `x,y`.

The puzzle calls the names unique, but the real input describes some locations more than once, and `X` has no line of
its own. So a line is not a definition but an equation, and the answer comes from all of them together. Errors:

- a line of another form, a name not in capital letters, or lines that contradict each other, also far from the wanted
  location or where that one is missing: `:malformed`;
- a wanted location that is missing (also in an empty input), not uniquely determined, or not at whole coordinates:
  `:no_answer`, as in Go, Swift and Kotlin. Rattle calls the last case unsupported.

**Difference from the other ports:** integers are exact, so no coordinate and no fraction is too large. Ruby is exact
too; the others refuse what does not fit 64 bits.

## Solution

Both axes have the same factors, so one elimination solves both. The wanted location is unique exactly when it can be
written without any other location; the rest of the system need not be determined.

- **Naive:** Gauss-Jordan elimination in whole numbers. A newly solved location disappears at once from all the earlier
  equations, by cross-multiplying. It refuses more than 2 000 statements as `:unsupported`. It shares only the parser
  and the final reduction to a coordinate with the reference.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). A statement is an expression that
  equals zero. Every location already solved is replaced in it, then it is solved for one with the factor 1 or −1 if
  there is one. Older solutions are left stale and are updated, and kept, only when one is needed. At the end the
  wanted location itself is updated as an expression: if any location is left in it, it is not unique.
- **Best = reference:** no idea for the solver itself gained more than 8 % (below).

Among several possible locations to solve for, the smallest name wins. The ports with an ordered container take the
first of the statement; a `Map` has no order of its own, and the amount of work must not depend on it.

## What Elixir and the BEAM brought

- **No explicit stack.** The other ports need one, as a chain of stale solutions can be as long as the input. Here
  `update/2` simply calls itself: the stack of a process grows on its heap.
- **Updating "in place" means returning the new map.** `update/2` returns the expression and the solutions, and every
  caller must keep both. Dropping the second still gives right answers, only quadratically slow, so it takes a test of
  its own (below).
- **No fractions in the standard library**, but four short functions on `{numerator, denominator}` are enough, without
  any check for overflow. As they are always in lowest terms, `@zero` can be a pattern in a function head.
- **`%{}` as a pattern matches every map**, not only the empty one, hence the guards `when terms == %{}`.

## Measurements

One warm call on the real input, parsing included. Elixir 1.20, Erlang/OTP 29, Apple M4 Pro, load average 10 to 16
(other agents working), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 36–38 ms | 36 ms | 39 ms |
| **reference** | **1.27 ms** | **1.27 ms** | 3.6 ms |

The reference took 5.6–6.0 ms at first, and 80 % of that was one detail of the shared `Aoc.Text.lines_of_words/1`: it
handed the list of 33 blanks to `:binary.split/3` again for every line, which prepared its search anew each time. With
one `:binary.compile_pattern/1` per input, reading the statements takes about a third of the part (0.43 ms). The naive
version was measured before that change, the chains below too.

A made-up input, a chain of n offsets followed n times by the same true line about its two ends, stays about linear in
the reference (load average about 11, medians of 5 or 7):

| n | naive | reference |
|---|---|---|
| 500 | 68 ms | 6.7 ms |
| 900 | 200 ms | 12 ms |
| 10 000 | refuses | 156 ms |
| 40 000 | refuses | 706 ms |

**Dense systems are slow.** With n random midpoints between n names almost every location ends up in every solution,
and the exact fractions grow: 0.3 s for 400 lines, 5 to 6 s for 800, 46 s for 1 200. The time grows by a power of the
size, unlike in a search, so there is no limit; the ports with 64-bit fractions should refuse such an input for an
overflow (read in their code, not run).

## Rejected attempts

Measured against 1.41–1.43 ms for the reference under a higher load:

- **Shortcuts for whole numbers** in the addition and multiplication of fractions: 1.30–1.31 ms, 8 % faster. Not worth
  two more clauses.
- **Solving for the smallest name whatever its factor:** 1.38–1.40 ms, within the noise. The rule of ±1 stays, as it
  is the shared algorithm and keeps whole numbers whole. The largest name instead of the smallest made no difference.

## Tests

`make test FILTER=day07`: both examples (`07-2.txt` is our own; the puzzle has none for part two); statements read
backwards; cycles, also one that gives thirds; a location twice in one statement; halves on the way and as a result;
wanted locations that are missing or not determined; repeated statements that agree or contradict each other; blanks,
`\r\n` and signs; malformed lines and invalid UTF-8; coordinates of 40 digits, 200 doublings and 200 halvings; chains of
20 000 offsets in order, reversed and shuffled, with rising and falling names, and with the repeated line above
(reference only); 100 seeded random inputs of more than 32 locations, each with and without a line that may be false,
on which both versions agree and any answer to the true ones must be the real place; the accepted answers.

Checked by breaking the reference:

- no check that the wanted location is unique: the examples, the cycles, the undetermined locations, the random
  inputs and others fail;
- contradictions ignored: the four tests with contradictions fail, the random inputs among them;
- no preference for a factor of ±1: no test fails, as only the size of the fractions changes;
- updated solutions are not kept: only the chain with the repeated line fails, by its time limit.
