//! Criterion benchmarks for day 4. Run with `cargo bench --bench day04`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

advent_of_code::include_solution!(day04 = "../src/bin/04.rs");

fn bench_day04(c: &mut Criterion) {
    let input = advent_of_code::bench_input(4, None);
    // Both versions must agree before comparing their speed.
    let expected = day04::part_one_naive(&input);
    assert!(expected.is_some());
    assert_eq!(day04::part_one(&input), expected);

    // The helpers in isolation, on all barcodes of the input (pre-split, so no line search).
    // `black_box` on each parse result, or the compiler may skip building the unused planes.
    // Only barcodes that fit the bit planes (at most 64 positions) get `Planes`.
    let barcodes: Vec<&[u8]> = input
        .lines()
        .map(str::as_bytes)
        .filter(|line| !line.is_empty())
        .collect();
    let planes: Vec<day04::Planes> = barcodes
        .iter()
        .filter_map(|barcode| day04::Planes::parse(barcode))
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
    advent_of_code::bench_fns!(group, &input, day04::part_one_naive, day04::part_one,);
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
    advent_of_code::bench_fns!(group, &input, day04::flatten);
    advent_of_code::bench_fns!(group, &raw, day04::min_period_naive);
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
    advent_of_code::bench_fns!(group, &input, day04::part_two_naive, day04::part_two,);
    group.finish();
}

criterion_group!(benches, bench_day04);
criterion_main!(benches);
