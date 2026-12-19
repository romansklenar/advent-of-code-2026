# What we learnt (AoC 2026, days 1–12)

A summary of the lessons from all twelve days: how to solve, verify and optimise puzzles in
Rust, and how an AI agent works with them. Details with measurements are in `docs/dayNN.md`. Here
are only the general conclusions and references to the days where they showed up.

## 1. Correctness comes before speed

- **From the puzzle you can only guess what the input will contain.** On day 7, 192 names repeated
  in the input, even though the puzzle made them seem unique. The parser, which rejected
  duplicates, returned `None`. That is why the real input is always run before submitting and the
  result is verified independently.
- **Independent verification must be truly independent.** These three forms proved useful:
  - a different algorithm (the naive version);
  - a different language and a different formulation, for example Python with exact fractions
    (day 7) or variables on edges instead of cells (day 9);
  - for search puzzles, **checking the solution itself**, not just the number. On day 9 Python
    walked the whole loop and verified that it is the only one and contains all cells. Rust also
    verified that no other solution exists;
  - when the full check is too slow, **a lower and an upper bound that meet**. On day 10 Python
    could not search the 12-robot region, but the minimum for a 7-robot subset (a lower bound for
    the whole region) was 28, and a pruned depth-first search found a 28-instruction sequence that
    the simulation confirmed (the upper bound).
- **The naive version stays as a reference.** Tests and benchmarks check `naive == optimised`,
  and since 2026-12-08 CI does so too (`cargo test --benches`). Thanks to this, optimisation can be
  bold, because a regression shows up immediately.
- **`tests/answers.rs` guards the accepted answers.** Neither refactoring, `/simplify` nor code
  review can silently change an answer on the real input.
- **Generated inputs find more bugs than the examples from the puzzle.** It works best to generate
  *solved* instances and then hide part of the information. On day 9 a random loop was built from
  a spanning tree over 2 × 2 blocks, and boards with 0–95 % of the cells hidden also covered the
  backtracking search branch (83 of 210 boards). Random inputs are deterministic (`XorShift` with a
  fixed seed), so every failure can be reproduced.
- **A correct answer does not prove the code correct.** On day 10 the generated mazes showed that
  part two assumed the robot was local cell 0 while numbering cells in grid order. In the examples
  and the real input every robot stood in the top-left cell of its maze, so the accepted answer was
  right by luck. Generators also test the generator's own assumptions: "every broadcast region is
  solvable" was false (two mazes may never line up), and IDA* never stops on such a region.
- **Code review finds different bugs than tests.** Typically it is about how the naive and the fast
  version behave on nonsensical input (day 9: a contradictory board returned `Some` and `None`), or
  about overflow (days 5 and 7). The rule from day 9: a corrupted input crashes with a message
  (`panic!`), `None` means only "no solution exists", and the input check is in one function
  shared by all versions.

## 2. Optimisation: measure, don't guess

- **The biggest speed-up comes from a different view of the problem.** Micro-optimisations add much
  less. Examples:
  - day 8: mapping the position backwards instead of building the string;
  - day 7: dependency-driven propagation;
  - day 9: realising that narrowing down the shapes is the same as the "degree 2" rule on edges.
    One solver then handled both parts and was 13× faster;
  - day 10: a search guided by an admissible lower bound instead of a blind BFS over all joint
    robot positions: 63.5 s → 0.78 s (IDA*) → 44 ms (A*) → 12.5 ms (A* with an array instead of a
    hash map for small states).
- **Sometimes the problem only becomes small when you run it backwards.** On day 11 the
  program, run forwards symbolically, split into up to 2^93 pieces and never finished. Run
  backwards from the single target value, the set of inputs stayed a sorted list of at most
  74,860 intervals, and the answer took 1 ms. A short proof (every instruction is one-to-one
  on each of its two half-lines, so at most 2^n preimages) also showed that the answer is
  always finite, which removed a special case.
- **Summarise what the outside world can see.** On day 12 the map had a side of 19^10 cells.
  Each block of the recursive map was replaced by its "ports" (border cells a path can pass
  through) and the distances between them, computed level by level from the children's
  summaries. It is exact, and fast only because every block keeps at most one live port per
  side. A test now pins that assumption, because random rooms with doors anywhere on the
  border grew to 494 ports and made the same method crawl.
- **When the naive version cannot run on the real input, give it a size parameter.** Day 12's
  brute force (`solve_naive(input, expansions)`) builds the map and runs a BFS for 0–2
  expansions; the hierarchical solution must match it there, on the example, on the real input
  and on 300 random schematics.
- **Pick the search by the shape of the problem, not by habit.** IDA* won with many robots and
  short paths but repeated its work 400 times on a 469-step path; a dense BFS won only there.
  A* with a bucket queue matched the better of the two everywhere, with one algorithm.
- **Intuition about speed is often wrong.** These were slower:
  - a stricter parser (day 1);
  - a byte-by-byte parser instead of `lines()` (day 3);
  - a hardware square root via `f64` with a correction (day 8);
  - a FIFO queue instead of a stack (day 9, +20 %).

  Every attempt therefore goes into the documentation with its numbers, rejected ones too.
- **Compare only within the same build and on a quiet machine.** On day 4 one step looked like an
  improvement, but in the same build it turned out to be a regression. When agents run
  concurrently, measurements are noisy, so afterwards everything was re-measured sequentially
  ("Sequential re-measurement" in days 1–8).
- **Criterion compares with the last saved run, not with the "original".** On day 9 it reported
  −37 %, because the last run was the rejected FIFO attempt. For an honest comparison:
  `cargo bench --bench dayNN -- --save-baseline before` and then `-- --baseline before`.
- **Count the work, not just the time.** On day 9 a counter showed 180,000 queue pops for 19,000
  cells. Most of it was unnecessary work from loading the input. Two small changes (drain the
  queue, don't push a finished cell back into it) cut 25 % of the time and 80 % of the memory.
- **DHAT reveals what a benchmark doesn't see:** repeated vector growth and unnecessary
  allocations. On day 9 peak memory dropped from 1 MB to 0.39 MB.
- **Hashing can dominate a search.** On day 10 A* spent most of its time in the hash map; an array
  indexed by the packed state (when it fits in 22 bits) cut 35 %. The repo's `FxHasher` mixes
  poorly for `u64` keys whose varying bits are high, so `u128` keys were faster than `u64`.
- **A panic message can cost more than the check.** On day 11, a format string with
  `String::from_utf8_lossy` inside a small parser helper made part one 55 % slower, because it
  stopped the helper from being inlined. Moving the panic into a `#[cold]` `#[inline(never)]`
  function left only +10 % for checking every fixed part of each line.
- **On a busy machine, compare by alternating.** On day 11 the load average was 14–25.
  Absolute times moved by tens of percent between runs, but measuring the old and the new
  version alternately, twice each, gave a clear answer.
- **Abstractions in Rust are not always free.** On day 9, replacing a hand-unrolled loop with an
  iterator (`cell_edges`) slowed the naive solver down by 45 %. We found out only because we
  re-measured after the refactoring. The cause was found by reverting the changes method by method
  (bisection).
- **"Simplification" is also a performance change.** After `/simplify` the benchmarks must be run,
  and for every change that makes things slower we decide whether the readability is worth it.

## 3. Process and the competition

- **On the leaderboard the submission time counts, not the speed of the code.** From day 9 the
  order is: solve → pass the examples → verify independently → submit → only then optimise, test
  and document. Day 9 had both stars 3 minutes after release (6:00–6:03); the rest of the work
  came afterwards.
- **First a straightforward, correct solution.** The first version of day 9 (propagation +
  backtracking search, no optimisations) ran in under 16 ms. Optimising before submitting would
  only have caused delay. On day 10 the naive BFS took a minute, which was still faster than
  writing something clever: part two was accepted 17 minutes after release.
- **A fast parser must reject what the strict one rejects.** On day 11 the byte parser skipped
  fixed text by length, so `acc = acc - 5` would have been read as `acc + 5` without any
  error. Random tests generated only valid programs and could not see it; code review did.
- **The last star may not be an answer at all.** Day 12's second star is a button on the
  website once all other stars are collected; it cannot be submitted through aoc-cli, so the
  scheduled run reported it instead of guessing.
- **The scratchpad can disappear.** On day 12 the session paused and the scratchpad was wiped,
  taking the Python prototype with it. Results that matter (independent-check numbers) belong
  in the docs or the commit message, not only in temporary files.
- **Analyse the input before choosing an algorithm.** A short Python script on day 10 showed that
  every maze is a tree with exactly one robot and one shelter per component, which made part one a
  sum of BFS distances and part two collision-free.
- **Don't commit code that the test suite cannot run.** The submitted day 10 search took a minute
  in release, and `tests/answers.rs` runs in debug, so it was replaced by the faster search before
  the part-two commit.
- **Plan A for hard puzzles:** constraint propagation, and only when it is not enough, backtracking
  search. On day 9 the search never even ran, but it was ready and the tests cover it.

## 4. Working with agents and tools

- **Parallel subagents (one per day or part) speed up the work, but need rules:**
  - their own `CARGO_TARGET_DIR`;
  - no `cargo fmt` over the whole project (format only your own files with `rustfmt`);
  - no git;
  - add `[[bench]]` only once the benchmark file exists (otherwise every `cargo` command
    breaks).
- **Review and `/simplify` as four independent views** (reuse, simplification, efficiency, the
  right level of fixes) find more than a single general one. The findings must still be evaluated
  and re-measured, not adopted blindly.
- **The pre-commit check must actually stop the commit.** On day 9 a commit went out with clippy
  warnings, because `cargo clippy | grep …` succeeds even when there are warnings.
  Correct: `cargo clippy --all-targets -- -D warnings && git commit …`.
- **Commits per part can be split even retroactively**, if the state after the first part is saved
  as a snapshot. Each commit is then verified in its own `git worktree` (build, clippy, tests with
  the real inputs). Beware of `git filter-branch --all`: it also rewrites the backups and
  `origin/main`.
- **Sandbox:** aoc-cli, `git push` and `gh` must run outside the sandbox (the proxy breaks TLS).
  A security hook blocks commands in which it sees a bare `set`, even inside a heredoc.
  Longer scripts are therefore better saved to a file.
- **A scheduled run (a cron inside the session) works only while the session is running and the
  Mac is not asleep.** On the morning of 2026-12-09 it worked.

## 5. Security and AoC rules

- Inputs, downloaded puzzles and `data/answers.txt` are in `.gitignore` and have never been in the
  git history. Since 2026-12-13 the docs do not quote the accepted answers either; they point to
  `data/answers.txt` (older commits still contain them; the history was not rewritten). The session cookie lives outside the repo (`~/.adventofcode.session`, `chmod 600`)
  and is never printed.
- The documentation describes the puzzles in our own words. The examples from the puzzles in
  `data/examples/` are a grey zone: in a private repo they are fine, but consider them before
  publishing. Finished solutions are better published only after the event ends (after
  2026-12-12, or after the evaluation on 2027-01-03).

## 6. Comparison with a human Rust expert

On 2026-12-12 we compared days 1–11 with the solutions of Jakub Beránek (Kobzol, a long-time Rust
and rustc developer, [github.com/Kobzol/advent-of-code/2026](https://github.com/Kobzol/advent-of-code/tree/main/2026)).
We read the code and also ran his binaries on our inputs. His repo is a competitor's notebook:
one commit per day, part one overwritten or left as dead code, no tests, constants from his
input hard-coded, rejected answers noted in comments.

- **He writes 3–10× less solving code.** Most of our extra code is micro-optimisation of days
  that run in microseconds anyway (day 1: 90 lines for 59 → 17 µs; day 2: four kept variants of
  a 1 µs problem; the day 5 `Seen` bitmap for 94 values; the day 11 byte parser for ~7 µs). Rule:
  **optimise only what takes milliseconds**, keep **one** naive reference per part.
- **What the simplification cost** (A/B against the previous commit, 2026-12-13): day 7 part
  two 68 → 148 µs (`num-rational` has no fast path for whole numbers), day 11 part one 2 → 11 µs
  (no byte parser), day 2 part two 0.55 → 0.91 µs. Everything else, including every day that uses
  the Fx hash (1, 5, 6, 7 part one, 10), is unchanged. That is ~0.1 ms in total for ~300 fewer
  lines, the trade the comparison recommended.
- **Libraries before hand-written code.** He uses `hashbrown` + `fxhash` through one alias
  (`type Map<K, V> = HashMap<K, V, FxBuildHasher>`), `itertools` (`counts`,
  `multi_cartesian_product`), `pathfinding` (`bfs`, `astar`), `rayon` and z3. We wrote our own
  FxHasher, BFS/A* and a rational type (`Ratio`, day 7) because of a self-imposed
  "no new dependencies" rule. That rule cost hundreds of lines.
- **Model the problem, then hand it over.** A canonical form plus a set (day 3: the sorted corners
  of a square) is obviously correct; our counting needed a uniqueness argument. A solver (z3) is
  a fast way to get *an* answer, for example linear equations on day 7 or Manhattan distances on day 6.
- **…but a solver does not prove uniqueness.** On day 7 the system has rank 790 for 891 unknowns;
  z3 returns *some* model, so he looped "solve, ban the point, try again" with a constant that
  fits only his input. Our elimination proves that `X` is determined. On day 8 a closed-form
  `isqrt` beats a new z3 solver per step.
- **Without tests, the input decides.** His code crashed on our input on day 2 (a trailing
  newline). On day 4 it cannot give our answer: an exponential search with `CUTOFF = 17` ran for
  more than 120 s and printed a wrong value. His comments record rejected answers on several
  days (e.g. "too high" on days 3 and 4). We submitted no wrong answer; the tests against naive
  versions and independent checks paid for themselves. Where both solutions use the same
  algorithm (days 9 part one, 10 and 11), his gave the same answers, ours in ms instead of seconds.
- **Idioms worth adopting:**
  - let-chains (`if let Some(c) = it.next() && it.next().is_none()`);
  - slice patterns (`if let [c] = &v[..]`);
  - a consuming `fn next(mut self, …) -> Self` state step;
  - `iter().cycle().zip(…skip(len))` for periodicity;
  - `AtomicUsize::fetch_min` for a shared bound under rayon;
  - `main() -> anyhow::Result<()>`.

## 7. The Ruby and Go versions

On 2026-12-09 we rewrote days 1–9 from scratch in Ruby and compiled them with the Spinel AOT
compiler. The lessons from that (algorithm vs. language vs. compiler, optimisation in Ruby with
YJIT, warm and cold measurement, working with agents) are in
[`ruby/docs/lessons.md`](../../ruby/docs/lessons.md).

The Go port (days 1–12, standard library only, with PGO and cold-start measurements) and a
comparison of all three languages (warm and cold times, lines of code) are in
[`go/docs/lessons.md`](../../go/docs/lessons.md); why the experiment exists and what it produced
is in [`README.md`](../../README.md); Rust timings from the same run as Go are in
[`docs/benchmarks.md`](../../docs/benchmarks.md).

## 8. One reference algorithm per day (2026-12-19)

For a benchmark that compares languages on the same algorithm, `part_one` / `part_two` of every
day now follow [`docs/algorithms.md`](../../docs/algorithms.md): standard library only (std
`HashMap`/`HashSet`), checked 64-bit integers with overflow as `None`, dense arrays only where the
puzzle bounds the domain. The crates `rustc-hash`, `num-rational` and `num-traits` and the
`advent_of_code::fx` module were removed from the reference (see below for their return in
`best`), so the FxHash, `num-rational` and `i128` notes above no longer describe `part_one` /
`part_two`; each `docs/dayNN.md` records what its day gave up and the timings before and after.

The same day the earlier optimised versions came back as `best::part_one_best` /
`best::part_two_best` (restored from commit `90e72ff`), for a second benchmark, "best per
language". So the crates and `advent_of_code::fx` are back, used only inside `best`. Lesson: when
a rewrite deletes code that another comparison may still want, keep it beside the new code (or at
least note the commit) instead of relying on history; three roles per part (reference, best, naive
oracle) are cheap to keep honest because one test and one bench assert all three agree.
