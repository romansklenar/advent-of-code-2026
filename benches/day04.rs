//! Criterion benchmarks for day 4. Run with `cargo bench --bench day04`.
//! The solution file is compiled in as a module via `#[path]` (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

#[path = "../src/bin/04.rs"]
#[allow(dead_code, unused_imports)] // `main`, `DAY` and the test module are unused here
mod day04;

/// The real input (gitignored); falls back to the example when it is missing, e.g. in CI.
fn input() -> String {
    std::fs::read_to_string("data/inputs/04.txt")
        .ok()
        .filter(|text| !text.trim().is_empty())
        .unwrap_or_else(|| std::fs::read_to_string("data/examples/04.txt").unwrap())
}

fn bench_day04(c: &mut Criterion) {
    let input = input();
    // Both versions must agree before comparing their speed.
    let expected = day04::part_one_naive(&input);
    assert!(expected.is_some());
    assert_eq!(day04::part_one(&input), expected);

    // The helpers in isolation, on all barcodes of the input (pre-split, so no line search).
    // `black_box` on each parse result, or the compiler may skip building the unused planes.
    let barcodes: Vec<&[u8]> = input
        .lines()
        .map(str::as_bytes)
        .filter(|line| !line.is_empty())
        .collect();
    let planes: Vec<day04::Planes> = barcodes
        .iter()
        .map(|barcode| day04::Planes::parse(barcode).unwrap())
        .collect();

    let mut group = c.benchmark_group("day04");
    group.bench_function("min_period_naive", |b| {
        b.iter(|| {
            black_box(&barcodes)
                .iter()
                .map(|barcode| day04::min_period_naive(barcode))
                .sum::<usize>()
        })
    });
    group.bench_function("planes_parse", |b| {
        b.iter(|| {
            black_box(&barcodes)
                .iter()
                .filter_map(|barcode| black_box(day04::Planes::parse(barcode)))
                .count()
        })
    });
    group.bench_function("planes_min_period", |b| {
        b.iter(|| {
            black_box(&planes)
                .iter()
                .map(day04::Planes::min_period)
                .sum::<usize>()
        })
    });
    group.bench_function("part_one_naive", |b| {
        b.iter(|| day04::part_one_naive(black_box(&input)))
    });
    group.bench_function("part_one", |b| {
        b.iter(|| day04::part_one(black_box(&input)))
    });
    group.finish();
}

criterion_group!(benches, bench_day04);
criterion_main!(benches);
