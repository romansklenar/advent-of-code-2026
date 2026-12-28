# What we learnt: the Elixir port (2026-12-28)

Days 1–12 written again from scratch in Elixir 1.20 on Erlang/OTP 29, with nothing but the standard library. One agent
per day, each with a clean context: first its own solution, only then the other ports' docs, never their code. Then two
correctness reviews, one readability review and a comparison with public solutions ([`community.md`](community.md)).
Details are in `dayNN.md`; lessons of the other ports: [Rust](../../rust/docs/lessons.md),
[Go](../../go/docs/lessons.md), [Ruby](../../ruby/docs/lessons.md), [Rattle](../../rattle/docs/lessons.md),
[Swift](../../swift/docs/lessons.md), [Kotlin](../../kotlin/docs/lessons.md).

All times here are **provisional**: an Apple M4 Pro with other work running (load average 4 to 10).

## 1. Speed: where the time goes

- **Three days make up nearly all of it:** 9, 10 and 12, the ones that keep a large state and change it all the time.
  The references take 37 and 50 ms (day 9), 126 ms (day 10 part two) and 120 ms (day 12). Everything else together takes
  about 30 ms.
- **Changing an immutable map is the price.** On day 9 every decided side rewrites two entries. The same rules on
  `:atomics`, the only mutable array without a table or a process of its own, are 6.5× faster on both parts.
- **Reading text is no weak spot,** if the functions of the virtual machine do it. `:binary.split/3` with a list of
  blanks takes 28 µs on day 1, matching byte by byte in Elixir 41 µs, appending byte by byte 290 µs.
- **`Integer.parse/1` is 3.6× slower than `String.to_integer/1` with a `rescue`,** so the one helper that reads numbers
  has the only `rescue` in the code.
- **A pattern prepared again for every line cost more than all the solving.** `:binary.split/3` got its 33 blanks anew
  for each line; one `:binary.compile_pattern/1` per input made day 7 4.4× faster. Measuring the helper on day 1 had
  not shown it, as that day splits its text in a single call.
- **A tuple is a fast read-only array.** Day 3's map as a tuple of tuples is twice as fast as a `MapSet` of cells.
- **Integers beyond 60 bits live on the heap.** Bit masks of a whole row, the fastest version of day 3 in Rust, lose to
  that tuple here.
- **There is no heap** (priority queue) in OTP 29. `:gb_sets` does the job, but took over a third of day 12.
- **The garbage collector is visible.** Day 10 is 20 to 35 % faster in a process that starts with a large heap. Our
  benchmark keeps the default, as that is what a program gets.

## 2. Start

- **The virtual machine alone takes 110 ms** to start and stop, an escript that prints a line 126 ms, a release 176 ms,
  `mix run` 272 ms.
- **There is hardly a warm-up.** Erlang compiles a module to machine code when it loads it. The first call is 1 to 20 ms
  slower than a warm one, mostly from loading code, where the JVM needs seconds.

## 3. What Elixir is like for these puzzles

- **What helps:** patterns in function heads (day 9's rules, day 11's grammar and day 5's buttons read like the puzzle),
  `with` for steps that can fail, `for … reduce`, tuples that compare element by element, and errors as plain values.
- **Exact integers remove a whole class of cases** and open another: a value can grow until it fills the memory. Day 5
  needs a limit on digits, day 8 one on the work per letter, and beyond about a million digits the virtual machine
  itself gives up, which the harness turns into "unsupported" in one place.
- **Deep recursion is safe:** the stack grows on the heap. Day 7 needs no explicit stack, unlike the other ports.
- **Undoing a guess is free,** as the old board is still there. But every open guess keeps its memory.
- **Traps:**
  - a map of up to 32 keys iterates in ascending order, a larger one does not, so a missing tie-break passes small
    tests;
  - `1..0` counts down, `1..0//1` is empty;
  - `%{}` as a pattern matches every map;
  - `length/1` walks the list;
  - `String.split/1` and `String.trim/1` know Unicode, but not every control character;
  - an atom is greater than every number: `nil > 9_999` is true.

## 4. Tests and review

- **The reviews found no wrong answer** in hundreds of thousands of random and mutated inputs. They found a best version
  that refused what the reference answers (day 5), two limits that did not bound the time, on day 8 (20 s) and day 10
  (18 s), and dense systems on day 7 that take 46 s (now documented).
- **Agreement hides what the versions share.** `assert_agreement` passes when both refuse through the same parser.
  Limits and allowed characters need tests with fixed answers; three gaps were of this kind.
- **A new test can be wrong as well.** Two of ours failed on correct code first: in one of them another limit refused
  the input before the one it was meant for, so it would also have passed on broken code.
- **Twelve authors write the same thing twelve times:** the setup of the tests, the refusal of a large input, the check
  of the characters. The review across all days moved them to `Aoc.DayCase`, `Aoc.Result.check/2` and
  `Aoc.Text.all_bytes?/2`.
- **Reading others paid off once:** a public solution showed how to halve the work of day 12. The other ports' references
  do not have that shortcut, so the row of day 12 does not compare languages alone.

## 5. Several cores

Days 10 (part two) and 12 have independent pieces that take milliseconds: the regions, and the rooms of a level.
`lib/aoc/parallel.ex` runs them with `Task.async_stream/3`, about 40 lines. As in Ruby this is a category of its own, not a
row next to the other languages, which all use one core. Number of cores set with `+S`, one run each, load average 7
to 9 (so the machine had few idle cores):

| Cores | Day 10 part two | Day 12 |
|---|---|---|
| best version, one process | 66–67 ms | 79–81 ms |
| 1 | 100 ms | 153 ms |
| 2 | 71 ms | 81 ms |
| 4 | 59 ms | 53 ms |
| 8 | 58 ms | 35 ms |
| 12 | 57–58 ms | 32–35 ms |

- **Day 10 gains little,** probably because its largest region alone takes most of the time, as in Ruby.
- **A process gets a copy of all that its function holds on to.** At first the function of day 12 held the map of all
  rooms: 181 ms, more than twice as slow as without processes. Giving each process only its own diagram made it 34 ms.
- **One core is much worse than no processes** here; part of that is the busy machine (the runs got 0.8 of a processor).

## 6. Rejected

- **A best version for day 6:** 1.9× faster, but 148 lines for 1.3 ms.
- **Benchee, Credo, Dialyzer:** packages from Hex, or a database of types; `mix format` and the compiler's warnings as
  errors were enough.
- **`:graph`, new in OTP 29,** for the oracle of day 6: shorter, but eight times slower.

## 7. Tools

- **Everything in one directory:** `elixir/.toolchain/`, 0.2 GB, from ready-made builds in 14 seconds. Nothing was
  written to the home directory.
- **Mix runs in the Bash sandbox** once its lock, which needs a local port, is off (`MIX_OS_CONCURRENCY_LOCK=0`).
- **`make check` takes about 10 seconds,** compilation included, so agents ran it often.
