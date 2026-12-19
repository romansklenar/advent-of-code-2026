//! Criterion benchmarks for day 12. Run with `cargo bench --bench day12`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

advent_of_code::include_solution!(day12 = "../src/bin/12.rs");
use day12::best;

fn bench_day12(c: &mut Criterion) {
    let input = advent_of_code::bench_input(12, None);
    // The map after all 8 expansions is far too large to build, so the naive walk and the
    // reference are compared on one expansion.
    // (`assert!` instead of `assert_eq!`, so a failure does not print an answer.)
    assert!(
        day12::solve(&input, 1) == day12::solve_naive(&input, 1),
        "solve"
    );
    assert!(
        best::solve(&input, 1) == day12::solve(&input, 1),
        "best::solve"
    );
    assert!(
        best::part_one_best(&input) == day12::part_one(&input),
        "part_one_best"
    );

    let mut group = c.benchmark_group("day12");
    group.sample_size(10);
    group.bench_function("naive_one_expansion", |b| {
        b.iter(|| day12::solve_naive(black_box(&input), 1))
    });
    group.bench_function("solve_one_expansion", |b| {
        b.iter(|| day12::solve(black_box(&input), 1))
    });
    group.bench_function("best_solve_one_expansion", |b| {
        b.iter(|| best::solve(black_box(&input), 1))
    });
    group.finish();

    let mut group = c.benchmark_group("day12_full");
    advent_of_code::bench_fns!(group, &input, day12::part_one, best::part_one_best);
    group.finish();
}

criterion_group!(benches, bench_day12);
criterion_main!(benches);
