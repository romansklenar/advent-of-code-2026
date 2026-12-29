# Day 1: Dusty Shed (Kotlin)

Solution: [`Day01.kt`](../src/commonMain/kotlin/aoc/day01/Day01.kt) · tests:
[`Day01Test.kt`](../src/commonTest/kotlin/aoc/day01/Day01Test.kt) · other languages:
[Rust](../../rust/docs/day01.md), [Go](../../go/docs/day01.md), [Swift](../../swift/docs/day01.md),
[Python](../../python/docs/day01.md), [Elixir](../../elixir/docs/day01.md),
[Elm](../../elm/docs/day01.md), [Ruby](../../ruby/docs/day01.md),
[Rattle](../../rattle/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs. Part one: the product of the three most frequent IDs. Part two: the product of
the three least frequent ones, among those present.

The puzzle does not say what happens on equal counts; as in the other ports, the smaller ID ranks first in both
parts. Every character up to the space separates IDs, no other blank does. Errors:

- fewer than three distinct IDs, also an empty input: no answer;
- a word that is not an integer that fits a `Long`: malformed;
- a product beyond `Long`: unsupported. The IDs are multiplied in rank order, so two huge IDs ranked before a 0 are
  refused, although the product is 0.

## Solution

The parts differ only in the ranking, a `Comparator` passed in.

- **Naive:** counts each distinct ID by going through the whole list again, sorts all the counts and takes three.
  O(n · k + k log k) for n IDs, k of them distinct. It shares the parser, the two rankings and the product with the
  reference, so tests with fixed answers check those.
- **Reference:** the shared algorithm of [`algorithms.md`](../../docs/algorithms.md). Counts in a `HashMap`, then goes
  through the counts once and keeps the best three in a sorted list. O(n + k).
- **Best = reference:** a part takes far less than a millisecond.

## What Kotlin and the JVM brought

- **`groupingBy { … }.eachCountTo(HashMap())` counts in one expression**, as fast as the loop written out (below).
  Plain `eachCount()` would give a linked map.
- **`compareByDescending { … }.thenBy { … }` reads like the rule.** Negating a key to turn the order around is a trap:
  `-Long.MIN_VALUE` is `Long.MIN_VALUE` again.
- **`*` wraps around silently**, so the product uses `timesExact`. With a plain `*` only the overflow test fails; the
  example and the real input do not notice.
- **The first call takes about 4 ms, a hundred times the warm one**. The likely reason is that the JVM starts by interpreting;
  this was not profiled.

## Measurements

One warm call on the real input, parsing included, `make bench DAYS=1`, two runs. Kotlin 2.5.0, JDK 25, Apple M4 Pro,
load average 4.4 to 4.7 (other work running), so **provisional**:

| Version | Part one | Part two | First call |
|---|---|---|---|
| naive | 428–432 µs | 429–430 µs | 11–12 ms |
| **reference** | **40–41 µs** | **41–42 µs** | 4 ms |

The rejected variants below ran in turns with the reference, part one, three rounds. The load average was 3.7 before
the first round and 19 after the last, so the ranges are wider:

| Variant of the reference | Time | Against the reference |
|---|---|---|
| **the reference itself** | **40–41 µs** | |
| numbers read straight from the text, no words | 25–27 µs | 1.6× faster |
| counting in a loop written out | 43–46 µs | 1.1× slower |
| sorting all the counts | 48–51 µs | 1.2× slower |
| `split(Regex)` | 56–61 µs | 1.4× slower |
| `lineSequence` + `trim` | 64–67 µs | 1.6× slower |

The third round of `split(Regex)`, under the highest load, did not become steady and is left out.

## Rejected attempts

- **Reading the numbers straight from the text** saves about 15 µs, more than any other change, probably because it
  builds neither the list of words nor a string per ID (not profiled). It needs its own loop for digits, signs and
  overflow, some twenty lines in place of `words` and `toNumber()`, too much code for microseconds.
- **`split(Regex)` and `lineSequence` + `trim`** are slower than the shared `words`, and no shorter. Lines would also
  allow only one ID per line.
- **Reading bytes instead of characters** was not repeated with this solution. An earlier experiment (load 4.5) found
  no difference: 46 against 45 µs for words, 31 against 32 µs for numbers read directly.
- **Sorting all the counts** is one function shorter, but slower and not the shared algorithm.

Not tried: an array of counts in place of the map, as in Rust's best variant. It assumes small IDs, and at this size
it is not worth the code.

## Tests

`make test FILTER=Day01Test`: the example; ties, also for the third place only; fewer than three distinct IDs and empty
input; spaces, tabs, blank lines, `\r\n` and signs; malformed words and an ID beyond `Long`; products at and beyond the
edge of `Long`, and a zero before and after the overflow; 1 000 seeded random lists of few different IDs, on which both
versions agree; the accepted answers.

Checked by breaking the code:

- the one pass keeps the earlier of two equal counts: the tie test and the random lists fail;
- the one pass never replaces the third: the example and the accepted answers fail too;
- the larger ID ranks first in both versions: only the tie test fails, as the versions still agree;
- a plain `*`: only the overflow test fails.
