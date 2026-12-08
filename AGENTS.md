# Advent of Code 2026 – Rust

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
     (`cargo bench --bench dayNN`); the bench includes the solution via `#[path]`, so helpers it
     measures must be `pub`;
   - keep the first straightforward version as `*_naive` (pub): tests and the benchmark check
     that the optimised version gives the same result, and the benchmark compares their speed;
   - quick timing: `cargo time NN`; heap profiling: `cargo solve NN --dhat` (writes `dhat-heap-NN-part1.json` and
     `dhat-heap-NN-part2.json`; the second exists, empty, even while part two returns `None`).
6. Document every day in `docs/dayNN.md` (in Czech, for the user): the task in our own words
   (never copy the puzzle text or input), the algorithm and its complexity, every optimisation
   with before/after measurements and why it helped (including rejected attempts), tests,
   benchmark and profiling results, open questions. Update it when part two or an optimisation lands.

## Conventions (from the existing code)

- `part_one` / `part_two` take `&str` and return `Option<T>` for any `T: Display`: `u64` by default
  (the scaffold template), `String` when the answer is not a number (days 7 and 8).
- Multiple examples: `data/examples/NN-2.txt` + `read_file_part("examples", DAY, 2)`.
- Shared helpers belong in `src/lib.rs` (next to `pub mod template;`), not in the template module.
- Don't edit `src/template/**` except for deliberate, documented local changes. Current ones:
  `runner.rs` writes one DHAT report per day and part (`dhat-heap-NN-partP.json`).
- aoc-cli 0.12.0 is installed globally in `~/.cargo/bin` (`cargo install aoc-cli --version 0.12.0 --locked`);
  that directory must be on `PATH` (the template runs plain `aoc`).
- Session cookie: `~/.adventofcode.session` (chmod 600, never print it).
- aoc-cli needs to run outside the Bash sandbox (the sandbox proxy causes a TLS "certificate was not trusted" error).
- Always ask the user before `--submit`.
- `cargo scaffold NN` stops with an error if `src/bin/NN.rs` exists; with `--overwrite` it also empties
  `data/inputs/NN.txt` and `data/examples/NN.txt`, so never use `--overwrite` on a day in progress.
- `data/inputs/` and `data/puzzles/` are gitignored: AoC asks people not to publish inputs. Examples are committed.
- `cargo solve NN` builds the solution in debug; add `--release` for an optimized run (the alias only builds the runner in release).
- Before a commit: `cargo fmt`, `cargo clippy`, `cargo test`. While several agents edit the project in
  parallel, `cargo fmt` would also reformat their unfinished files: format only your own files with
  `rustfmt --edition 2024 <files>` and run `cargo fmt --check` once everyone is done.
