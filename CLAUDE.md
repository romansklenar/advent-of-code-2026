# Advent of Code 2026 – Rust

Based on the template https://github.com/fspoettel/advent-of-code-rust (commit 13811932).
AoC 2026 has **12 days** (`Day::LAST = 12`, derived from `AOC_YEAR` in `.cargo/config.toml`).
Day 12 has only part one (scaffolded from `src/template_last_day.txt`).

## Workflow per day

1. `cargo scaffold <day>` (or `cargo scaffold <day> --download`, or `cargo today`, if aoc-cli is installed)
   creates `src/bin/NN.rs`, `data/inputs/NN.txt`, `data/examples/NN.txt`.
2. Paste the example from the puzzle into `data/examples/NN.txt`, set the expected values in the tests.
3. `cargo test --bin NN` until the example passes, then `cargo solve NN` against the real input.
4. Submit: `cargo solve NN --submit 1` (needs aoc-cli).

## Conventions (from the existing code)

- `part_one` / `part_two` take `&str` and return `Option<u64>`. Change the return type if needed.
- Multiple examples: `data/examples/NN-2.txt` + `read_file_part("examples", DAY, 2)`.
- Shared helpers belong in `src/lib.rs` (next to `pub mod template;`), not in the template module.
- Don't edit `src/template/**` unless fixing the template itself.
- `data/inputs/` and `data/puzzles/` are gitignored: AoC asks people not to publish inputs. Examples are committed.
- `cargo solve NN` builds the solution in debug; add `--release` for an optimized run (the alias only builds the runner in release).
- Before a commit: `cargo fmt`, `cargo clippy`, `cargo test`.
