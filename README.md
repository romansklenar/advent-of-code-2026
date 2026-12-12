<img src="./.assets/christmas_ferris.png" width="164">

# 🎄 Advent of Code 2026

Solutions for [Advent of Code 2026](https://adventofcode.com/2026) (12 days, 24 stars) in three
languages, written as an experiment: the same puzzles solved from scratch in Rust, Ruby and Go,
to compare what the algorithm, the language and the compiler each contribute, and how AI agents
handle such a project. **Why, how, the results and where to find everything:
[`EXPERIMENT.md`](./EXPERIMENT.md).**

| Language | Directory | Notes |
|---|---|---|
| Rust | [`rust/`](./rust/) | Based on [fspoettel/advent-of-code-rust](https://github.com/fspoettel/advent-of-code-rust); tests, criterion benchmarks, DHAT profiles, naive reference versions. Per-day notes in [`rust/docs/`](./rust/docs/) |
| Ruby | [`ruby/`](./ruby/) | Re-solved from scratch; CRuby + YJIT vs the Spinel AOT compiler. Notes in [`ruby/docs/`](./ruby/docs/) |
| Go | [`go/`](./go/) | Re-solved from scratch, standard library only; naive twins, `go test` benchmarks, pprof, PGO and cold-start runs. Notes in [`go/docs/`](./go/docs/) |

All languages share [`data/`](./data/): the examples are committed, the personal inputs, puzzle
texts and accepted answers are not (AoC asks people not to publish them).

```sh
cd rust && cargo test && cargo solve 01 --release   # Rust
cd ruby && bundle exec rake                          # Ruby
cd go && make check && go run ./cmd/solve 1          # Go
```

Contributor and agent rules: [`AGENTS.md`](./AGENTS.md).
