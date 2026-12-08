//! Criterion benchmarks for day 2. Run with `cargo bench --bench day02`.
//! The solution file is compiled in as a module via `#[path]` (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

#[path = "../src/bin/02.rs"]
#[allow(dead_code, unused_imports)] // `main`, `DAY` and the test module are unused here
mod day02;

/// The real input (gitignored); falls back to the example when it is missing, e.g. in CI.
fn input() -> String {
    std::fs::read_to_string("data/inputs/02.txt")
        .ok()
        .filter(|text| !text.trim().is_empty())
        .unwrap_or_else(|| std::fs::read_to_string("data/examples/02.txt").unwrap())
}

fn bench_day02(c: &mut Criterion) {
    let input = input();
    // Both versions must agree before comparing their speed.
    assert_eq!(day02::part_one(&input), day02::part_one_naive(&input));
    let expected_two = day02::part_two_naive(&input);
    assert_eq!(day02::part_two_counts(&input), expected_two);
    assert_eq!(day02::part_two_histogram(&input), expected_two);
    assert_eq!(day02::part_two(&input), expected_two);

    let mut group = c.benchmark_group("day02");
    group.bench_function("part_one_naive", |b| {
        b.iter(|| day02::part_one_naive(black_box(&input)))
    });
    group.bench_function("part_one", |b| {
        b.iter(|| day02::part_one(black_box(&input)))
    });
    group.bench_function("part_two_naive", |b| {
        b.iter(|| day02::part_two_naive(black_box(&input)))
    });
    group.bench_function("part_two_counts", |b| {
        b.iter(|| day02::part_two_counts(black_box(&input)))
    });
    group.bench_function("color_counts", |b| {
        b.iter(|| day02::color_counts(black_box(&input)))
    });
    group.bench_function("part_two_histogram", |b| {
        b.iter(|| day02::part_two_histogram(black_box(&input)))
    });
    group.bench_function("part_two", |b| {
        b.iter(|| day02::part_two(black_box(&input)))
    });
    group.finish();
}

criterion_group!(benches, bench_day02);
criterion_main!(benches);
