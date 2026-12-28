# What we learnt: the Swift port (2026-12-28)

Days 1–12 written again from scratch in Swift 6.4, standard library only. One agent per day, each with a
clean context: first its own solution that reaches the accepted answers, only then the other ports' docs,
never their code. Then two correctness reviews and one readability review across all days. Details are in
`dayNN.md`; lessons of the other ports: [Rust](../../rust/docs/lessons.md), [Go](../../go/docs/lessons.md),
[Ruby](../../ruby/docs/lessons.md).

## 1. Speed: close to Go in total, far behind on text

Reference algorithms, one warm call on the real input, Apple M4 Pro, Swift then Go in the same session, load
average 2.5–4.2. **Provisional:** the cross-language table is measured on one quiet x86-64 machine
([`../../docs/benchmarks.md`](../../docs/benchmarks.md)) and does not include Swift yet.

| Day | Swift, part 1 / 2 | Go, part 1 / 2 | Swift / Go |
|---|---|---|---|
| 1 | 81 / 82 µs | 52 / 45 µs | 1.5× / 1.8× |
| 2 | 4.4 / 4.8 µs | 0.66 / 0.87 µs | 6.7× / 5.5× |
| 3 | 62 / 591 µs | 48 / 473 µs | 1.3× / 1.2× |
| 4 | 175 / 201 µs | 71 / 96 µs | 2.5× / 2.1× |
| 5 | 8.6 µs / 1.08 ms | 4.9 µs / 0.61 ms | 1.7× / 1.8× |
| 6 | 718 / 707 µs | 169 / 164 µs | 4.3× / 4.3× |
| 7 | 777 / 753 µs | 213 / 205 µs | 3.6× / 3.7× |
| 8 | 6.7 / 10.3 µs | 2.2 / 3.4 µs | 3.1× / 3.0× |
| 9 | 1.10 / 1.14 ms | 1.31 / 1.47 ms | 0.8× / 0.8× |
| 10 | 119 µs / 24.1 ms | 124 µs / 20.7 ms | 1.0× / 1.2× |
| 11 | 83 / 183 µs | not measured / 55 µs | – / 3.3× |
| 12 | 16.3 ms | 14.5 ms | 1.1× |

- **The total is about 1.2× Go's** (without day 11 part one), because days 10 and 12 make up most of it and
  Swift keeps up there. On day 9, state in arrays and small option sets, it is faster.
- **Parsing is the weak spot:** the days that are mostly text are 2–7× slower. In a profile of day 6 the time
  is spread over `split`, hashing, allocation and `Int(_:)`, with no single cause.
- **Best variants** exist only for part two of day 5 (4×) and day 10 (2.4×). The latter mostly replaces the
  Dictionary with a flat array.

## 2. What Swift is like for these puzzles

- **Strings are safe and slow, bytes are fast.** `Character` knows about Unicode, so splitting by it cost
  3.8× on day 1. `"\r\n"` is one `Character`. Everything here parses `utf8`.
- **Overflow and bad indices trap**, in release builds too: never a silently wrong number, but a trap cannot
  be caught, so one bad input would kill the process. Hence the checked `adding`, `subtracting` and
  `multiplied(by:)`, and an eye on `abs(Int.min)`, `Int.min / -1` and `a..<b` with b < a.
- **Enums with associated values, tuple comparison and `switch` expressions** carry most of the readability.
- **Copy-on-write makes a copied board innocent to read and costly to run.** The search of day 9 keeps an
  undo log instead.
- **Missing in the standard library:** a heap, a rational number, trimming. Each took a few lines.
- **A generic helper is not always specialised.** On day 4 `trimmingPrefix(while:)` on bytes looked up
  metadata at run time; `drop(while:)` made part one 3.8× faster.

## 3. Memory

What we looked up (2026-12-28) and what it changed here:

- **An array is copied only when its storage is shared and then written**
  ([OptimizationTips](https://github.com/swiftlang/swift/blob/main/docs/OptimizationTips.rst)). Changing it in
  place through `mutating` or `inout`, with an undo log for the search, needs no unsafe code.
- **Depth times size is what fills memory.** The naive version of day 9 held one copy of the board per open
  attempt: 1.3 GB and 28 s on an empty 200 × 200 board. Allowing fewer attempts on larger boards took one line
  and brought it to 9 MB and 0.09 s.
- **A cheap necessary condition beats a faster search.** The chessboard check of day 9 turned a minute into
  0.04 ms, where no tuning of memory would have helped.
- **A Dictionary grows in powers of two and stays at most three quarters full**
  ([HashTable](https://github.com/swiftlang/swift/blob/main/stdlib/public/core/HashTable.swift)). Day 10 therefore limits
  its number of states, and its best variant uses a flat array where the states fit one.
- **Not used:** `InlineArray` ([SE-0453](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0453-vector.md)) and
  `span` ([SE-0456](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0456-stdlib-span-properties.md)) need macOS 26;
  `borrowing` and `consuming` would not remove a copy here.

## 4. Tests and review

- **A check that may abstain must say when it does.** A naive version may refuse a huge input. The shared
  agreement check then compared nothing and passed; making that a failure showed at once that some random
  boards of day 9 were never compared.
- **The reviews found no wrong answer and no trap** in tens of thousands of random and mutated inputs. What
  they found was in the net: a missing test for one limit (day 5), a memory limit that many tiny compartments
  slipped under (day 10), and a benchmark command that accepted days which do not exist.
- **Agents that do not see each other repeat each other.** Splitting text was written in eleven days, a
  little differently each time. The review across days moved the common cases to `Support/Text.swift`.

## 5. Rejected

- **A hand-written loop for `words`:** 10–25 % faster on days 1, 7 and 11, nothing on day 6, and three times
  as long. Not worth it (alternating runs, load about 4).
- **Typed throws everywhere:** used where a day's author found them natural; plain `throws` reads the same.

## 6. Tools

- **The Command Line Tools are enough**, without Xcode, but SwiftPM does not find the macro plugin of Swift
  Testing there; the `Makefile` passes its path.
- **SwiftPM does not build in the Bash sandbox**, and `swift format` cannot save files there.
- **Tests run in a release build** with `-enable-testing`: a debug build is far too slow for the naive versions.
- **The Darwin module links Foundation** although nothing uses it. `-dead_strip_dylibs` removes it, which
  shortened start-up by about 1 ms.
