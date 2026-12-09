# What we learnt (AoC 2026, days 1–9)

A summary of the lessons from the first nine days: how to solve, verify and optimise puzzles in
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
    verified that no other solution exists.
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
    One solver then handled both parts and was 13× faster.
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
  only have caused delay.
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
  git history. The session cookie lives outside the repo (`~/.adventofcode.session`, `chmod 600`)
  and is never printed.
- The documentation describes the puzzles in our own words. The examples from the puzzles in
  `data/examples/` are a grey zone: in a private repo they are fine, but consider them before
  publishing. Finished solutions are better published only after the event ends (after
  2026-12-12, or after the evaluation on 2027-01-03).

## 6. The Ruby version and Spinel

On 2026-12-09 we rewrote days 1–9 from scratch in Ruby and compiled them with the Spinel AOT
compiler. The lessons from that (algorithm vs. language vs. compiler, optimisation in Ruby with
YJIT, warm and cold measurement, working with agents) are in
[`../ruby/docs/lessons.md`](../ruby/docs/lessons.md).
