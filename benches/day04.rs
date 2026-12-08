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

    // Part two: the whole document is one barcode. Both versions must agree first.
    let expected = day04::part_two_naive(&input);
    assert!(expected.is_some());
    assert_eq!(day04::part_two(&input), expected);
    let answer = expected.unwrap() as usize;
    let codes = day04::flatten(&input).unwrap();
    // The naive period search works on the raw bytes (line breaks removed), as in `part_two_naive`.
    let raw: Vec<u8> = input
        .bytes()
        .filter(|&c| c != b'\n' && c != b'\r')
        .collect();

    let mut group = c.benchmark_group("day04_part2");
    group.bench_function("flatten", |b| b.iter(|| day04::flatten(black_box(&input))));
    group.bench_function("min_period_naive", |b| {
        b.iter(|| day04::min_period_naive(black_box(&raw)))
    });
    // Checking only the answer: the strided walk (`classes_fit` over all classes) vs. chunks.
    group.bench_function("answer_strided", |b| {
        b.iter(|| day04::classes_fit(black_box(&codes), answer, answer))
    });
    group.bench_function("answer_chunks", |b| {
        let mut slots = Vec::new();
        b.iter(|| day04::period_fits(black_box(&codes), answer, &mut slots))
    });
    // The whole search on the flattened barcode, for several sizes of the cheap filter
    // (0 = chunks only); `search_strided_only` walks every class strided, with no chunks.
    for classes in [0, 1, 4, 16] {
        group.bench_function(format!("search_filter{classes}"), |b| {
            let mut slots = Vec::new();
            b.iter(|| {
                let codes = black_box(&codes);
                (1..=codes.len())
                    .find(|&p| {
                        day04::classes_fit(codes, p, classes)
                            && day04::period_fits(codes, p, &mut slots)
                    })
                    .unwrap()
            })
        });
    }
    group.bench_function("search_strided_only", |b| {
        b.iter(|| {
            let codes = black_box(&codes);
            (1..=codes.len())
                .find(|&p| day04::classes_fit(codes, p, usize::MAX))
                .unwrap()
        })
    });
    group.bench_function("part_two_naive", |b| {
        b.iter(|| day04::part_two_naive(black_box(&input)))
    });
    group.bench_function("part_two", |b| {
        b.iter(|| day04::part_two(black_box(&input)))
    });
    group.finish();
}

criterion_group!(benches, bench_day04);
criterion_main!(benches);
