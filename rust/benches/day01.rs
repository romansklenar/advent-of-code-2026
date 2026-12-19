//! Criterion benchmarks for day 1. Run with `cargo bench --bench day01`.
//!
//! Solutions live in binaries (`src/bin/NN.rs`), which other crates cannot import, so
//! `include_solution!` compiles the solution file as a module of this bench instead, and
//! `bench_fns!` adds one benchmark per listed function (see `src/lib.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day01 = "../src/bin/01.rs");
use day01::best;

fn bench_day01(c: &mut Criterion) {
    let input = advent_of_code::bench_input(1, None);

    // Only compare speeds of versions that give the same answer.
    // (`assert!` instead of `assert_eq!`, so a failure does not print an answer.)
    assert!(
        day01::part_one(&input) == day01::part_one_naive(&input),
        "part_one"
    );
    assert!(
        day01::part_two(&input) == day01::part_two_naive(&input),
        "part_two"
    );
    // The best variant returns `u64` (IDs are unsigned there), the reference `i64`.
    let widen = |answer: Option<u64>| answer.and_then(|v| i64::try_from(v).ok());
    assert!(
        widen(best::part_one_best(&input)) == day01::part_one(&input),
        "part_one_best"
    );
    assert!(
        widen(best::part_two_best(&input)) == day01::part_two(&input),
        "part_two_best"
    );

    let mut group = c.benchmark_group("day01");
    advent_of_code::bench_fns!(
        group,
        &input,
        day01::part_one_naive,
        day01::part_one,
        best::part_one_best,
        day01::part_two_naive,
        day01::part_two,
        best::part_two_best,
    );
    group.finish();
}

criterion_group!(benches, bench_day01);
criterion_main!(benches);
