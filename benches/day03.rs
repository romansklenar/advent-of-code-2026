//! Criterion benchmarks for day 3. Run with `cargo bench --bench day03`.
//! The solution file is compiled in as a module via `#[path]` (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

#[path = "../src/bin/03.rs"]
#[allow(dead_code, unused_imports)] // `main`, `DAY` and the test module are unused here
mod day03;

/// The real input (gitignored); falls back to the example when it is missing, e.g. in CI.
fn input() -> String {
    std::fs::read_to_string("data/inputs/03.txt")
        .ok()
        .filter(|text| !text.trim().is_empty())
        .unwrap_or_else(|| std::fs::read_to_string("data/examples/03.txt").unwrap())
}

fn bench_day03(c: &mut Criterion) {
    let input = input();
    let forest = day03::Forest::parse(&input).unwrap();
    // Both versions must agree before comparing their speed.
    let expected = day03::count_squares_naive(&forest);
    assert_eq!(day03::count_squares(&forest), expected);
    assert_eq!(day03::count_squares_pairs(&forest), expected);
    let expected_rotated = day03::count_rotated_naive(&forest);
    assert_eq!(day03::count_rotated_pairs(&forest), expected_rotated);
    assert_eq!(day03::count_rotated_masks(&forest), expected_rotated);

    let mut group = c.benchmark_group("day03");
    group.bench_function("parse", |b| {
        b.iter(|| day03::Forest::parse(black_box(&input)))
    });
    group.bench_function("count_squares_naive", |b| {
        b.iter(|| day03::count_squares_naive(black_box(&forest)))
    });
    group.bench_function("count_squares", |b| {
        b.iter(|| day03::count_squares(black_box(&forest)))
    });
    group.bench_function("count_squares_pairs", |b| {
        b.iter(|| day03::count_squares_pairs(black_box(&forest)))
    });
    group.bench_function("part_one", |b| {
        b.iter(|| day03::part_one(black_box(&input)))
    });
    group.bench_function("count_rotated_naive", |b| {
        b.iter(|| day03::count_rotated_naive(black_box(&forest)))
    });
    group.bench_function("count_rotated_pairs", |b| {
        b.iter(|| day03::count_rotated_pairs(black_box(&forest)))
    });
    group.bench_function("count_rotated_masks", |b| {
        b.iter(|| day03::count_rotated_masks(black_box(&forest)))
    });
    group.bench_function("part_two", |b| {
        b.iter(|| day03::part_two(black_box(&input)))
    });
    group.finish();
}

criterion_group!(benches, bench_day03);
criterion_main!(benches);
