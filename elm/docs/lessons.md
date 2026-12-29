# What we learnt: the Elm port (2026-12-28)

Days 1–12 written again from scratch in Elm 0.19.3, run on Node 26, at first with nothing but `elm/core`; since
2026-12-29 with `elmcraft/core-extra` too (section 9). One agent per day, each
with a clean context: first its own solution, only then the other ports' docs, never their code. Then two correctness
reviews, one readability review and a comparison with public solutions ([`community.md`](community.md)). Details are in
`dayNN.md`; lessons of the other ports: [Rust](../../rust/docs/lessons.md), [Go](../../go/docs/lessons.md),
[Swift](../../swift/docs/lessons.md), [Kotlin](../../kotlin/docs/lessons.md), [Python](../../python/docs/lessons.md),
[Elixir](../../elixir/docs/lessons.md), [Ruby](../../ruby/docs/lessons.md), [Rattle](../../rattle/docs/lessons.md).

All times are from the quiet VM of [`docs/benchmarks.md`](../../docs/benchmarks.md), measured on 2026-12-29 in a run of
their own: 2.88 s for all references, 1.28 s with the best versions (2.37 and 0.97 s after elm-optimize-level-2).

**Against the others:** Elm is last in total, 3.8 times slower than Elixir and 2.0 times slower than Python, through days
9, 10 and 12. Without them it takes 80 ms, between Elixir (56) and Python (84).

## 1. Speed: where the time goes

- **Three days make up 97 % of it:** day 12 takes 1.19 s, day 10 part two 1.06 s, day 9 234 ms and 311 ms. No
  other part takes over 16.0 ms.
- **Comparing is the bottleneck, not computing.** Elm has no hash map; `Dict` and `Set` are trees that compare their
  keys with one generic function, `_Utils_cmp`. With tuples as keys it has 55 % of the samples of day 12 and 36 % of
  day 9.
- **The best versions avoid it.** Day 9 on a flat `Array` with bit masks is 5 to 6 times faster. Day 12 finds its routes
  once and then only adds, 47 times faster, but that is another algorithm. With both, all parts take 1.28 s.
- **Plain-looking operators call generic functions:**
  - `==` on a `Maybe`: `Array.get index table == Just False` had 83 % of the samples on day 5. A `case` is almost free;
  - `a <= b` on two `Int` variables, unlike a comparison with a literal. `rest <= 0` made a loop of day 8 6 times
    faster;
  - `{ record | field = … }` copies in a loop. Writing out all the fields made day 9's best 1.7 times faster.
- **Library functions that walk everything:** `Set.size`, `Dict.size` and `List.length` count each time, and `Set.diff`
  goes through its second set. `List.sortBy` computes its key again for every comparison.
- **Strict reading costs 2 to 3 times as much** as `String.words` and `String.toInt`. The first reader of words by line
  replaced 32 blanks in every line; doing it once for the whole text was 9 times faster.

## 2. The second build: elm-optimize-level-2

It takes the compiler's JavaScript and rewrites it, so the same sources give a second program. It knows nothing newer
than Elm 0.19.1 by its messages, but works with 0.19.3 and gives the same 23 answers. All references: 2.37 s instead of
2.88 s. The gain differs from part to part, from nothing (day 8) to 1.7× (day 2 part two); day 12 gains 1.1×.

## 3. Start

Our program takes 44 ms to start and stop on the VM, day 1 with both parts 66 ms. V8 compiles while the program runs: the
first call is 2 to 60 times slower than a warm one on short parts, but only 10 to 30 % on the long ones.

## 4. What Elm is like for these puzzles

- **"No runtime exceptions" nearly holds.** What still ends a program: `modBy 0`, a stack overflow and a full heap.
  Nothing in Elm can catch them, so solutions need limits, and the harness runs every suite in a process of its own.
- **Errors as values read well** with `Result`: in day 9's search a contradiction is just an `Err` that ends one board.
- **`case` on lists is a parser.** The lines of days 7, 8 and 11 match a pattern of words, and `_` is the malformed
  rest.
- **Undoing a guess is free,** as the old board is still there. But every open board keeps its memory.
- **Only a direct tail call is a loop.** `f (n - 1) list` is; `list |> f (n - 1)` and `Result.andThen (f …)` are not,
  and the compiler does not say so. Long made-up inputs found it.
- **Modules cannot import each other,** so a best version must not need its day's module. Shared code moves into a third
  one, or the caller passes functions.
- **No priority queue.** A `Set` has no function for its smallest element, and `Set.toList` copies it all. A leftist
  heap (`Heap`) is about 40 lines, and 2.2 times faster on day 12.
- **`elm-format` leaves no choices,** also not on long lines, so twelve authors look like one.

## 5. Numbers

An `Int` is a JavaScript number. We decided to stay with it: exact up to 2⁵³ − 1, checked sums and products, and
"unsupported" beyond. All 23 real inputs fit, also in between.

- `+`, `-` and `*` round silently beyond 2⁵³; `//`, `truncate` and `Bitwise` keep only 32 bits, also silently.
- **`String.toInt` is wrong even below 2⁵³:** it adds a digit's character code before it subtracts that of 0, so the
  last few numbers before the limit can come out off by one. `Text.toNumber` reads those with `String.toFloat`.
- A checked `Int` refuses where 64 bits would wrap around and come back. That costs day 11 an answer in rare cases.

## 6. Tests and review

- **The `elm-test` program did not fit:** it needs a local socket, which the sandbox forbids, and does not optimise. A
  runner of 86 lines on `Test.Runner` does both. In an optimised program `Expect.equal` prints `<internals>`, so our
  checks make their own messages.
- **The reviews found no wrong answer** in tens of thousands of random inputs. They found a limit that did not bound the
  time (day 10), one error reported in another order than in Swift and Kotlin, and limits that no
  test held at their real value.
- **Deleting code can hollow out a test.** One test compared day 10's reference with its best version. Without the best
  version it would have compared the reference with itself, and passed for ever.
- **CI sees other data.** Day 6's example has no answer in part two, so the check of all versions failed only where
  the real inputs are missing. Run it with the examples alone before the first push.

## 7. Measuring

- **A reply from a port waits for a timer** when questions follow quickly, up to a millisecond that is not the
  solution's. The computation happens inside `send`, so the benchmark times that call.
- **A worker thread** would catch a full heap, but slows down every start. Separate processes do the same.
- **Node's `--stack-size` beyond what the system gives** crashes the process instead of raising an error; 4 MB is safe.

## 8. Rejected

- **A best version for day 10:** 2.2 times faster, for 295 lines and a second copy of the search.
- **elm-review:** elm-format, the compiler and the reviews left nothing for it that we knew of. It was not tried.
- **Native compilers for Elm:** those we heard of were in alpha or in closed beta. None was tried.

## 9. From elm/core alone to core-extra (2026-12-29)

With `elm/core` alone every day carried helpers of its own, and the same ones came up again and again. For readability
`elmcraft/core-extra` came in, and with it the modules `Grid`, `Search`, `Heap` and `Fraction`. The algorithms and all
answers and errors are unchanged: the old and the new program agreed for every version on the examples, the real inputs
and over 2 000 damaged copies of them.

- **What reads better:** `Result.Extra.filter Unsupported (\trees -> Set.size trees <= maxTrees)` in the middle of a pipeline
  replaced a dozen `if … then Err … else Ok …`; `combineMap` and `foldlWhileOk` made our own module `Results` superfluous;
  `Dict.Extra.frequencies`, `List.Extra.maximumBy`, `count`, `find`, `remove` and `groupWhile` each replaced a function.
- **One breadth-first search instead of four** (day 6, two on day 10, day 12), one set of directions instead of two.
- **What it saved:** the twelve days went from 4 667 to 4 125 lines, all of `src/` with the shared modules from 5 909 to
  5 684.
- **What it cost:** almost nothing in total. Compared with the old program on the same machine, days 10 and 12 take as long
  as before, day 9 is about 5 % faster, day 3 part two about 7 % and day 7 about 11 % slower.
- **Not every helper fits a hot loop.** Day 3's innermost loop with `takeWhile` and `count` took 2.3 times as long, so it
  is still written out. Its look-up of a cell through `Grid.at` cost a third more on a full map, for the tuple alone.
  `List.member letter [ ' ', … ]` for five `==` made day 2 twice as slow after elm-optimize-level-2. The total hides such
  things: compare part by part, and in both builds.
- **Two tricks for V8 were tried and not kept:** `a - b <= 0` for `a <= b` gained 3 % on day 12, 2 % on day 10 and nothing
  on day 3; filling up variants with `()` to equal shapes gained 5 % more on day 12. elm-optimize-level-2 gains more without a change
  to the code.
- **Copied code hid behind the rule** "standard library only", which came from languages with a large one. Elm's is small
  on purpose, and `core-extra` is the common answer.

## 10. Tools

- **Everything in one directory:** `elm/.toolchain/`, 0.4 GB. Nothing we found was written to the home directory.
- **All but the installation runs in the Bash sandbox,** also `npm ci` and the first download of Elm's packages.
- **`make check` takes 14 seconds.** Elm compiles all twelve days in about a second.
