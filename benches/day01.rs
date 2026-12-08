//! Criterion benchmarks for day 1. Run with `cargo bench --bench day01`.
//!
//! Solutions live in binaries (`src/bin/NN.rs`), which other crates cannot import.
//! `#[path]` compiles the solution file as a module of this bench instead.

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

#[path = "../src/bin/01.rs"]
#[allow(dead_code, unused_imports)] // `main`, `DAY` and the test module are unused here
mod day01;

fn bench_day01(c: &mut Criterion) {
    let input = advent_of_code::bench_input(1, None);

    // Only compare speeds of versions that give the same answer.
    assert_eq!(
        day01::part_one(&input),
        day01::part_one_naive(&input),
        "part_one"
    );
    let expected = day01::part_two_naive(&input);
    assert_eq!(day01::part_two(&input), expected, "part_two");
    assert_eq!(day01::part_two_sorted(&input), expected, "part_two_sorted");

    let mut group = c.benchmark_group("day01");
    // black_box keeps the compiler from optimising the work away.
    group.bench_function("parse_ids", |b| {
        b.iter(|| day01::parse_ids(black_box(&input)))
    });
    group.bench_function("part_one_naive", |b| {
        b.iter(|| day01::part_one_naive(black_box(&input)))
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
