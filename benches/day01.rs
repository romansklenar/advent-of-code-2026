//! Criterion benchmarks for day 1. Run with `cargo bench --bench day01`.
//!
//! Solutions live in binaries (`src/bin/NN.rs`), which other crates cannot import.
//! `#[path]` compiles the solution file as a module of this bench instead.

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

#[path = "../src/bin/01.rs"]
#[allow(dead_code, unused_imports)] // `main`, `DAY` and the test module are unused here
mod day01;

/// The real input (gitignored); falls back to the example when it is missing, e.g. in CI.
fn input() -> String {
    std::fs::read_to_string("data/inputs/01.txt")
        .ok()
        .filter(|text| !text.trim().is_empty())
        .unwrap_or_else(|| std::fs::read_to_string("data/examples/01.txt").unwrap())
}

fn bench_day01(c: &mut Criterion) {
    let input = input();

    // Only compare speeds of versions that give the same answer.
    let expected = day01::part_two_naive(&input);
    assert_eq!(day01::part_two(&input), expected, "part_two");
    assert_eq!(day01::part_two_sorted(&input), expected, "part_two_sorted");

    let mut group = c.benchmark_group("day01");
    // black_box keeps the compiler from optimising the work away.
    group.bench_function("parse_ids", |b| {
        b.iter(|| day01::parse_ids(black_box(&input)))
    });
    group.bench_function("part_one", |b| {
        b.iter(|| day01::part_one(black_box(&input)))
    });
    group.bench_function("part_two_naive", |b| {
        b.iter(|| day01::part_two_naive(black_box(&input)))
    });
    group.bench_function("part_two_sorted", |b| {
        b.iter(|| day01::part_two_sorted(black_box(&input)))
    });
    group.bench_function("part_two", |b| {
        b.iter(|| day01::part_two(black_box(&input)))
    });
    group.finish();
}

criterion_group!(benches, bench_day01);
criterion_main!(benches);
