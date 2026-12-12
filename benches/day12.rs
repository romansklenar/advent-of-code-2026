//! Criterion benchmarks for day 12. Run with `cargo bench --bench day12`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

advent_of_code::include_solution!(day12 = "../src/bin/12.rs");

fn bench_day12(c: &mut Criterion) {
    let input = advent_of_code::bench_input(12, None);
    // The map after all 8 expansions is far too large to build, so only the hierarchical
    // solution can solve the puzzle. Both are compared on one expansion (6859 × 6859 cells
    // on the real input).
    assert_eq!(day12::solve(&input, 1), day12::solve_naive(&input, 1));

    let mut group = c.benchmark_group("day12");
    group.sample_size(10);
    group.bench_function("naive_one_expansion", |b| {
        b.iter(|| day12::solve_naive(black_box(&input), 1))
    });
    group.bench_function("solve_one_expansion", |b| {
        b.iter(|| day12::solve(black_box(&input), 1))
    });
    group.finish();

    let mut group = c.benchmark_group("day12_full");
    advent_of_code::bench_fns!(group, &input, day12::parse, day12::part_one);
    group.finish();
}

criterion_group!(benches, bench_day12);
criterion_main!(benches);
