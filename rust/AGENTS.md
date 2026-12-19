# Advent of Code 2026 – Rust (`rust/`)

Repo-wide rules (layout, shared `data/`, privacy, submitting, commits) are in `../AGENTS.md`.
Run every command below from `rust/`. `rust/data` is a symlink to the shared `../data`, so the
template's paths relative to the working directory (`data/inputs/NN.txt`, …) work unchanged.

Based on the template https://github.com/fspoettel/advent-of-code-rust (commit 13811932).
AoC 2026 has **12 days** (`Day::LAST = 12`, derived from `AOC_YEAR` in `.cargo/config.toml`).
Day 12 has only part one (scaffolded from `src/template_last_day.txt`).

## Workflow per day

From day 9 on (decided 2026-12-08): the private leaderboard scores *when* an answer is submitted,
not how fast the code runs, and part two unlocks only after part one is accepted. So:
solve → pass the example → ask the user and submit → only then optimise, benchmark, review, document.
Days 1–8 (catch-up on 2026-12-08) are the exception: tests, benchmarks, profiling and docs are done
*before* submitting, as the user asked.

1. `cargo scaffold <day>` (or `cargo scaffold <day> --download`, or `cargo today`, if aoc-cli is installed)
   creates `src/bin/NN.rs`, `data/inputs/NN.txt`, `data/examples/NN.txt`.
2. Paste the example from the puzzle into `data/examples/NN.txt`, set the expected values in the tests.
3. `cargo test --bin NN` until the example passes, then `cargo solve NN` against the real input.
4. Submit: `cargo solve NN --submit 1` (needs aoc-cli). Always ask the user first.
5. Tests, benchmark and profiling for every day (the user is learning how this is done in Rust):
   - unit tests in `src/bin/NN.rs`: the example plus edge cases (`cargo test --bin NN`);
   - criterion benchmark `benches/dayNN.rs` + a `[[bench]]` entry in `Cargo.toml`
     (`cargo bench --bench dayNN`); the bench includes the solution with
     `advent_of_code::include_solution!(dayNN = "../src/bin/NN.rs")` (a `#[path]` module), so helpers it
     measures must be `pub`; `advent_of_code::bench_fns!` adds one benchmark per listed function;
   - keep the first straightforward version as `*_naive` (pub): tests and the benchmark check
     that `part_one` / `part_two` give the same result, and the benchmark compares their speed.
     One naive and one final version per part; rejected attempts live in the docs, not the code.
     Since 2026-12-19 `part_one` / `part_two` are the shared reference algorithm of
     `../docs/algorithms.md` (one algorithm per day for the cross-language benchmark): standard
     library only (std `HashMap`/`HashSet`, no FxHash), checked 64-bit integers (no `i128`/`u128`,
     overflow is `None`, never a panic), dense arrays only where the puzzle bounds the domain.
   - three roles per part since 2026-12-19: the reference (`part_one` / `part_two`, "same
     algorithm" benchmark), the fastest Rust version (`best::part_one_best` /
     `best::part_two_best` in a `pub mod best { … }` after the reference code, before its tests, "best per language"
     benchmark) and the naive twin (`*_naive`, the test oracle for both). The restrictions above
     apply only to the reference: `best` may use `advent_of_code::fx` (rustc-hash), `num-rational`,
     `i128`, dense arrays tuned to our input. Where the best variant is the reference, it is a
     one-line delegate (`super::part_two(input)`) and left out of the benchmark, or, for a whole
     day (days 2 and 9), there is no `best` module at all; the day's doc says so. `best::tests`
     checks the examples and agreement with the naive twin (day 11 part one, which has none: with
     the reference); each bench asserts reference == best (and naive == reference, on a smaller
     input where the naive version is too slow: days 10 and 12) before measuring. A best variant
     may return a wider or unsigned type than the reference (day 1 `u64`, day 11 part one `i128`);
     the bench converts before comparing;
     When the straightforward version is already the final one, there is no separate naive
     (day 11 part one, a plain simulation); when the naive version cannot run on the real input
     (day 12: the full map is far too large), it takes a size parameter instead
     (`solve_naive(input, expansions)`) and is compared on small sizes;
   - quick timing: `cargo time NN`; heap profiling: `cargo solve NN --dhat` (writes `dhat-heap-NN-part1.json` and
     `dhat-heap-NN-part2.json`; the second exists, empty, even while part two returns `None`, except on
     the last day, which has only part one).
   - comparing before/after: criterion compares with the *last saved run* (possibly a rejected
     experiment); save a named baseline first (`-- --save-baseline before`, then `-- --baseline before`).
6. Document every day in `docs/dayNN.md` (in English, like all docs in this repo): the task in our own words
   (never copy the puzzle text or input, never quote the accepted answers: point to `data/answers.txt`), the algorithm and its complexity, every optimisation
   with before/after measurements and why it helped (including rejected attempts), tests,
   benchmark and profiling results, open questions. Update it when part two or an optimisation lands.

## Conventions (from the existing code)

- `part_one` / `part_two` take `&str` and return `Option<T>` for any `T: Display`: `u64` by default
  (the scaffold template), `String` when the answer is not a number (day 6 part two, days 7 and 8),
  `i64` when it can be negative (days 1 and 11). `None` covers no answer, malformed input and
  unsupported input (e.g. an overflow) alike.
- Multiple examples: either files `data/examples/NN-2.txt` read with `read_file_part("examples", DAY, 2)`
  (days 2, 4, 7, 9), and/or small examples inside the test module: a `const` array when several
  tests share them (day 3), otherwise an inline array in the test (e.g. days 2, 4, 7).
- Shared helpers belong in `src/lib.rs` (next to `pub mod template;`), not in the template module.
  Current ones: `advent_of_code::rng::XorShift`
  (deterministic xorshift64 for randomised tests: `next`, `below`, `shuffle`; days 1, 2, 4–12),
  `advent_of_code::bench_input(day, example_part)` (every `benches/dayNN.rs`: the real input,
  or `data/examples/NN.txt` / `NN-P.txt` when it is missing, e.g. in CI) and the macros
  `include_solution!` / `bench_fns!` (benches and `tests/answers.rs`).
- Don't edit `src/template/**` except for deliberate, documented local changes. Current ones:
  - `runner.rs` writes one DHAT report per day and part (`dhat-heap-NN-partP.json`);
  - `runner.rs`, `commands/download.rs`, `commands/read.rs`: the aoc-cli install hint pins
    `--version 0.12.0 --locked`;
  - `day.rs`: the doc example imports `advent_of_code::template::Day`.
- aoc-cli 0.12.0 is installed globally in `~/.cargo/bin` (`cargo install aoc-cli --version 0.12.0 --locked`);
  that directory must be on `PATH` (the template runs plain `aoc`).
- Session cookie: `~/.adventofcode.session` (chmod 600, never print it).
- aoc-cli needs to run outside the Bash sandbox (the sandbox proxy causes a TLS "certificate was not trusted" error).
- Always ask the user before `--submit`.
- Accepted answers go to `data/answers.txt` (`NN P answer`, gitignored like the inputs).
  `tests/answers.rs` (part of `cargo test`) re-runs every part on the real input and fails if an
  answer changes, so refactoring cannot silently break a solved day. Wire each new day in with
  one `dayNN = "../src/bin/NN.rs"` entry in its `days!` list (it includes the solution and runs both
  parts, the reference and `best::`; a day without a `best` module goes after `best = reference:`,
  the last day, which has no `part_two`, after `part one only:`),
  and add its `[[bench]]` entry to `Cargo.toml`.
- `cargo scaffold NN` stops with an error if `src/bin/NN.rs` exists; with `--overwrite` it also empties
  `data/inputs/NN.txt` and `data/examples/NN.txt`, so never use `--overwrite` on a day in progress.
- `data/inputs/` and `data/puzzles/` are gitignored: AoC asks people not to publish inputs. Examples are committed.
- `cargo solve NN` builds the solution in debug; add `--release` for an optimized run (the alias only builds the runner in release).
- Before a commit: `cargo fmt`, `cargo clippy --all-targets -- -D warnings` (so a warning stops a
  `&& git commit` chain; piping clippy into `grep` does not), `cargo test`,
  `cargo test --lib --features test_lib` (the template's own tests only compile with that feature) and
  `cargo test --benches` (runs each benchmark once, so its naive == reference == best asserts run; CI does the
  same on the examples). While several agents edit the project in
  parallel, `cargo fmt` would also reformat their unfinished files: format only your own files with
  `rustfmt --edition 2024 <files>` and run `cargo fmt --check` once everyone is done.

General lessons learnt so far: `docs/lessons.md` (Rust) and `../ruby/docs/lessons.md` (Ruby and Spinel).
