# What we learnt: the Kotlin port (2026-12-28)

Days 1–12 written again from scratch in Kotlin 2.5, with nothing but the common standard library, so that the same
sources run on the JVM and as a Kotlin/Native program. One agent per day, each with a clean context: first its own
solution, only then the other ports' docs, never their code. Then two correctness reviews and one readability review.
Details are in `dayNN.md`; public solutions compared with ours in [`community.md`](community.md); lessons of the other
ports: [Rust](../../rust/docs/lessons.md), [Go](../../go/docs/lessons.md), [Ruby](../../ruby/docs/lessons.md),
[Rattle](../../rattle/docs/lessons.md), [Swift](../../swift/docs/lessons.md).

## 1. Speed: two answers, warm and cold

From the run of all languages on one quiet x86-64 VM ([`benchmarks.md`](../../docs/benchmarks.md)), all 23 parts:

| | Rust | Go | Swift | Kotlin/JVM | Kotlin/Native |
|---|---|---|---|---|---|
| same algorithm, warm | 65.3 ms | 88.0 ms | 100.8 ms | **115.0 ms** | **300.7 ms** |
| best per language, warm | 45.3 ms | 48.0 ms | 69.5 ms | **52.4 ms** | **121.8 ms** |
| start-up only | – | – | – | 71 ms (44 ms with an AOT cache) | 2 ms |
| day 1, the whole process | 1.5 ms | 2.5 ms | 3.1 ms | 146 ms (54 ms) | 4.3 ms |

- **Warm, the JVM is close to Go and Swift.** It needs 3 to 10 s to get there. The first call is 3 to 600 times slower
  than a warm one (most on the days of a few µs), so a program that runs once never sees these numbers.
- **Reading text is no weak spot here, unlike in Swift.** On the JVM a `String` read by index is as fast as a `ByteArray`
  (45 and 46 µs on day 1). A regular expression costs 1.4×.
- **Boxing is the weak spot.** `HashMap<Long, Int>` stores objects: about 70 % of the profile of day 10 part two, more
  than half of the port's total. An `IntArray` in its place is 2.1× faster on the VM, an `ArrayDeque<Int>` in place of an
  `IntArray` cost 1.5–1.8× on day 9.
- **The best algorithm still beats the language.** On day 12 a plain queue in place of the heap, with flat arrays, makes
  Kotlin the fastest of all ports (7.9 ms, natively 12.6 ms; Rust's best takes 15.8 ms).
- **On the VM two references without a best version take 2 ms** (day 3 and day 5, both part two), where faster ones are
  known: 3.0× with bit masks and 1.8× with whole numbers, both measured on the Mac. We kept the readable code: 40 and 100
  more lines to save about 2 ms of 52.

## 2. Kotlin/Native: the same sources, ahead of time

- **It compiled unchanged on the first try** and gives the same answers; all 167 tests pass. Only four small functions
  (file, environment, processor time, exit) are written twice.
- **It gains the start and loses the speed:** 2 ms instead of 71 ms, but 2.6× slower than the warm JVM and slower on every
  part, up to 5× on day 5. We did not profile why. For a day solved once it still wins every time, even day 10 (156 ms
  against 311 ms, or 177 ms with an AOT cache).
- **It resembles Ruby with Spinel** in the start, but not in the warm speed: Spinel also beats CRuby there.
- **The AOT cache of JDK 25** (`-XX:AOTCache`, one training run, a file of 15 MB) is the cheapest gain: a cold day
  takes 1.8 to 2.9 times less, without a change in the code.
- **A second target keeps the code portable.** With the JVM as the only target the compiler accepts `java.*` in common code.
  An unused WebAssembly target (1 MB) makes it check against the common library, so agents could not cheat by mistake.

## 3. What Kotlin is like for these puzzles

- **What helps:** `when` with guards and sealed types, data classes with operators (exact fractions read like
  arithmetic), `?:` with a function that returns `Nothing` (`toLongOrNull() ?: malformed(…)`), `groupingBy`, `inline`
  functions with lambdas, function references as a table of versions.
- **Integers wrap around silently.** Every author used `plusExact` and its siblings, and yet the trap caught the lead in a
  *test*: `99 * 99 * 1_001_001` is an `Int`. Shifts are a trap too: `1L shl 64` is 1.
- **The common library is smaller than the JVM's:** no priority queue, no `Math.addExact`, no `String.format`.
- **Library functions that do more than they say:** `lineSequence()` ends a line at a lone `\r`, `trim()` and
  `isWhitespace()` know Unicode, `toLong()` reads `+5` and the digits of other scripts, `associate` and `groupBy` make
  linked maps, `String.format` writes a decimal comma where the system does.
- **Small changes can cost a lot:** a range kept in a `val` instead of written in the loop cost up to 1.5× on day 9.

## 4. Tests and review

- **The reviews found no wrong answer** in hundreds of thousands of random and mutated inputs. They found a search whose
  limit did not bound its time (day 9: 28 s, now 0.3 s), a needless refusal through fractions multiplied before they were
  reduced (day 7), four ways to split lines, and a `bench --check` that passed when every version crashed.
- **A test can pass for the wrong reason.** A new test for day 12 was refused as expected, but through another opening.
  Only breaking the code showed it: every new test should fail once.
- **A prompt is a contract as well.** The two wrong error kinds came from the lead's own list of traps, not from an agent.
- **Contracts differ most at the edges** that no puzzle mentions: signs, blanks, limits. They are now listed in
  [`algorithms.md`](../../docs/algorithms.md).

## 5. Measuring on the JVM

- **Every version in a process of its own**, or the JIT's profile of the naive one shapes the next. The warm-up ends when
  five rounds of half a second agree within 3 %; on the VM every line became steady.
- **A cross-check with JMH** (once, on the Mac): 14.4 against 14.0–14.4 ms on day 10, but 47 against 40 µs on day 1. A plain
  loop outside both harnesses also gave 40 µs. Inlining, the thread, the way of reading the file and the heap size
  did not explain it. With `-XX:+UseSerialGC` the plain loop took 46 µs, so the garbage collector may be involved; we did
  not find out.
- **Bundler can drop a flag.** Not about Kotlin, but found by looking at a suspicious number: it restarts Ruby as the
  version pinned in `Gemfile.lock` and loses `--yjit`. Ruby's cold column of this run is without YJIT for that reason.

## 6. Tools

- **Everything in one directory:** mise, Gradle and all libraries go to `kotlin/.toolchain/` (0.8 GB); nothing was
  written to the home directory. Deleting it uninstalls everything.
- **Gradle does not run in the Bash sandbox** (it needs a local port); ktlint and the built program do.
- **Kotlin 2.5.0 fully supports Gradle up to 9.8.1**, so we did not take the newest one.
- **The daemon's memory adds up** with several agents: a heap of 1 GB and no separate Kotlin daemon were enough for four.
