//! Criterion benchmarks for day 5. Run with `cargo bench --bench day05`.
//! The solution file is compiled in as a module via `#[path]` (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::collections::HashSet;
use std::hint::black_box;

#[path = "../src/bin/05.rs"]
#[allow(dead_code, unused_imports)] // `main`, `DAY` and the test module are unused here
mod day05;

/// The real input (gitignored); falls back to the example when it is missing, e.g. in CI.
fn input() -> String {
    std::fs::read_to_string("data/inputs/05.txt")
        .ok()
        .filter(|text| !text.trim().is_empty())
        .unwrap_or_else(|| std::fs::read_to_string("data/examples/05.txt").unwrap())
}

fn bench_day05(c: &mut Criterion) {
    let input = input();
    let ops = day05::parse_ops(&input).unwrap();
    // Both versions (and every "seen" set below) must agree before comparing their speed.
    let expected = day05::part_one_naive(&input);
    assert_eq!(day05::part_one(&input), expected);

    let mut group = c.benchmark_group("day05");
    group.bench_function("part_one_naive", |b| {
        b.iter(|| day05::part_one_naive(black_box(&input)))
    });
    group.bench_function("part_one", |b| {
        b.iter(|| day05::part_one(black_box(&input)))
    });
    group.bench_function("parse_buttons", |b| {
        b.iter(|| day05::parse_buttons(black_box(&input)))
    });
    group.bench_function("parse_ops", |b| {
        b.iter(|| day05::parse_ops(black_box(&input)))
    });

    // The same search with three different "seen" sets: std SipHash, Fx hash, bitmap + Fx.
    let with_sip = |ops: &[day05::Op]| {
        let mut seen = HashSet::new();
        day05::sum_reachable_with(ops, 3, |value| seen.insert(value))
    };
    let with_fx = |ops: &[day05::Op]| {
        let mut seen = day05::FxHashSet::default();
        day05::sum_reachable_with(ops, 3, |value| seen.insert(value))
    };
    let with_bitmap = |ops: &[day05::Op]| day05::sum_reachable(ops, 3);
    assert_eq!(with_sip(&ops), expected);
    assert_eq!(with_fx(&ops), expected);
    assert_eq!(with_bitmap(&ops), expected);
    group.bench_function("search_siphash", |b| b.iter(|| with_sip(black_box(&ops))));
    group.bench_function("search_fxhash", |b| b.iter(|| with_fx(black_box(&ops))));
    group.bench_function("search_bitmap", |b| b.iter(|| with_bitmap(black_box(&ops))));
    group.finish();
}

criterion_group!(benches, bench_day05);
criterion_main!(benches);
