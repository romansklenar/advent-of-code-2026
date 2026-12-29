# What we learnt: the Python port (2026-12-28)

Days 1–12 written again from scratch in Python 3.15, with nothing but the standard library. One agent per day, each with
a clean context: first its own solution, only then the other ports' docs, never their code. Then two correctness reviews
and one readability review. Details are in `dayNN.md`; public solutions compared with ours in
[`community.md`](community.md); lessons of the other ports: [Rust](../../rust/docs/lessons.md),
[Go](../../go/docs/lessons.md), [Ruby](../../ruby/docs/lessons.md), [Rattle](../../rattle/docs/lessons.md),
[Swift](../../swift/docs/lessons.md), [Kotlin](../../kotlin/docs/lessons.md),
[Elixir](../../elixir/docs/lessons.md), [Elm](../../elm/docs/lessons.md).

## 1. Speed

From the run of all languages on one quiet x86-64 VM on 2026-12-29 ([`benchmarks.md`](../../docs/benchmarks.md)), all 23
parts, warm:

| | Python | Python + JIT | Ruby + YJIT | Elixir | Go |
|---|---|---|---|---|---|
| same algorithm | **1,459 ms** | **1,413 ms** | 606 ms | 763 ms | 85 ms |
| best per language | **498 ms** | **502 ms** | 561 ms | 390 ms | 47 ms |

- **With the same algorithm Python is 2.4 times slower than Ruby with YJIT** and 17 times slower than Go. Most of the
  distance to Ruby is one part: day 10 part two takes 870 ms, 5.3 times longer. On days 1, 6 and 12 the two are close.
- **With its best versions Python passes Ruby in total,** although only days 9, 10 and 12 have one: they save 961 ms. On
  day 9 whole-board integers beat Ruby's 14.4 and 17.0 ms with 2.0 and 8.7 ms, on day 12 flat lists its 357 with 98 ms.
- **Days 10 and 12 are 89 % of the time** of the references. Eleven of the 23 parts take less than 5 ms, eight of them less than
  half a millisecond.
- **Work done in C is cheap, a step of the interpreter is not.** `Counter`, `str.translate`, sets and slices beat
  written-out loops. An object per step costs most: on day 11 a `NamedTuple` for each change made part two 2.5 times
  slower than a plain pair, on day 12 a generator with a tuple per door is a large part of the reference's time.
- **An integer of any width is a data structure.** On day 9 a map of the board is one integer, and a few `&`, `|` and
  shifts apply a rule to every tile: 16 times faster in part one, 5 times in part two. On day 3 the same trick gained
  almost nothing, as there each map has only a few trees to visit.
- **Remember what a part of the state does.** On day 10 the search over two halves of the robots, each a dictionary that
  fills itself (`__missing__`), is three times faster than over single robots.
- **Strict reading costs about as much as the loose one again:** `words` and `to_number` against `split` and `int`. Day 1
  is 1.8 times slower for it, most other days a few per cent.
- **The JIT of CPython helps a little: 3 % in total.** It is built in and off by default. On the VM day 3 got 1.25–1.35×
  faster, day 1 1.2×, days 8, 9, 11 and day 5 part two 1.1–1.15×, day 12 1.08×; days 4, 6, 7 and 10 stayed within 5 %. The best version of
  day 10 got 5 % **slower**, day 2 part two 25 % (10 to 12 µs). The Mac showed the same order with somewhat larger gains.
- **The start: about 15 ms on the Mac,** harness included. The VM's first cold numbers were wrong (section 4).

## 2. What Python is like for these puzzles

- **What helps:** `match` on a list of words is a whole grammar (days 7, 8, 11), closures as buttons (day 5), `Counter`,
  `heapq`, `pairwise`, `Fraction` that mixes with `int` under the same operators (day 7), dictionaries that keep their
  order, a `for` loop over a list that grows as a queue.
- **Exact integers remove a class of errors and open another.** No overflow, no checked helpers, no refusals at 64 bits.
  But nothing stops a number from growing: a replacement of digits (day 5) and dense fractions (day 7) needed limits
  of their own.
- **`lazy from … import` (new in 3.15)** lets a day and its best version import each other.
- **Functions that accept more than they say:** `split()` and `strip()` know the blanks of every script, `int()` reads
  `1_000`, ` 7` and `٤`. Hence `aoc/text.py`.
- **Traps that fail silently:** a negative index reads from the other end (day 3), a slice past the end is just shorter
  (day 8), `/` gives a float, `Counter.most_common` ranks equal counts by their first appearance (day 1; neither the
  example nor the real input notices), `complex` is made of floats (day 6).
- **Traps that fail loudly but late:** `len()` of a `range` and `bisect` over one stop at 64 bits (day 8).
- **`str +=` in a loop is fast only for a plain local variable.** A generator expression further down that reads the
  string turned 0.03 s into 6 s (day 8). A `bytearray` has no such trap.
- **`mypy --strict` cost little:** `type` aliases document the data, and `int | None` for "no way" found its uses.

## 3. Tests and review

- **The reviews found no wrong answer** in more than 150,000 random and mutated inputs, compared with oracles of their
  own and with Go. They found inputs of some kilobytes that took minutes or gigabytes: a plain queue instead of a heap (day 12:
  26 s, now 0.5 s), pairs listed before the limit was checked and a limit that did not count a cache (day 10: more than
  1.9 GB, now 0.3 GB), fractions that grow (day 7) and a set without a limit (day 5).
- **A faster version can be faster because it forgets a guarantee.** The queue on day 12 was 1.6 times faster on the real
  input. We went back to the heap.
- **Check the tests by breaking the code.** Of 22 deliberate breaks after the review, three were not noticed, although
  two of them had a new test written for exactly that.
- **While breaking code, turn off bytecode.** Python decides by the size and the second of the last change whether to
  compile again, so an edit of the same size runs the old code and shows a false result. `PYTHONDONTWRITEBYTECODE=1`, and
  delete `__pycache__`.
- **The harness needs a review too.** `bench` gave a time to a version that crashed.
- **Twelve authors have twelve styles.** Limits of naive versions had seven forms. A rule in the README for names,
  limits and queues before the first day would have saved the work.
- **The prompt was wrong three times:** ragged maps (day 3) are malformed, comparing neighbours (day 4) does fail the
  examples, and the best version imported in the wrong direction. The agents noticed the first two, the lead the third.

## 4. Tools

- **Everything in one directory:** mise, pip and the caches go to `python/.toolchain/` (0.2 GB).
- **mise 2026.10.2 could not verify the origin of ruff 0.17.8** and refused to install it, although `gh attestation verify`
  confirms it. We kept the check on and install ruff with pip, as mypy; the binary is the same.
- **A suspicious number again had a reason.** On the VM the start took 66 ms. The archive of Python for Linux has 1135 `.py`
  files of the library and 3 `.pyc`, and it was unpacked as root, so each start compiled the library again and could not
  save the result. On the Mac the same state takes 37 ms instead of 15. `compileall` in `bench-setup.sh` repairs it.
- **Everything but the installation runs in the Bash sandbox,** unlike SwiftPM and Gradle.
