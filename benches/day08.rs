//! Criterion benchmarks for day 8. Run with `cargo bench --bench day08`.
//! The solution file is compiled in as a module via `#[path]` (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

#[path = "../src/bin/08.rs"]
#[allow(dead_code, unused_imports)] // `main`, `DAY` and the test module are unused here
mod day08;

/// The real input (gitignored); falls back to the example when it is missing, e.g. in CI.
fn input() -> String {
    std::fs::read_to_string("data/inputs/08.txt")
        .ok()
        .filter(|text| !text.trim().is_empty())
        .unwrap_or_else(|| std::fs::read_to_string("data/examples/08.txt").unwrap())
}

/// Same seed, but the password starts at letter 1 000 000: shows how the versions scale.
fn far_input(input: &str) -> String {
    let seed = day08::parse(input).unwrap().seed;
    let seed = std::str::from_utf8(seed).unwrap();
    format!("Seed: {seed}\nPassword start: 1000000\nPassword length: 16")
}

fn bench_inputs(c: &mut Criterion, group_name: &str, input: &str) {
    // All versions must agree before comparing their speed.
    let expected = day08::part_one_naive(input);
    assert!(expected.is_some());
    assert_eq!(day08::part_one(input), expected);
    assert_eq!(
        day08::part_one_with(input, day08::extend_prealloc),
        expected
    );
    assert_eq!(day08::part_one_with(input, day08::extend_within), expected);

    let mut group = c.benchmark_group(group_name);
    group.bench_function("parse", |b| b.iter(|| day08::parse(black_box(input))));
    group.bench_function("part_one_naive", |b| {
        b.iter(|| day08::part_one_naive(black_box(input)))
    });
    group.bench_function("part_one_prealloc", |b| {
        b.iter(|| day08::part_one_with(black_box(input), day08::extend_prealloc))
    });
    group.bench_function("part_one_within", |b| {
        b.iter(|| day08::part_one_with(black_box(input), day08::extend_within))
    });
    group.bench_function("part_one", |b| b.iter(|| day08::part_one(black_box(input))));
    group.finish();
}

fn bench_day08(c: &mut Criterion) {
    let input = input();
    bench_inputs(c, "day08", &input);
    bench_inputs(c, "day08_far", &far_input(&input));

    // The backward mapping alone, for one letter far away (the string is never built).
    let seed = day08::parse(&input).unwrap().seed;
    let mut group = c.benchmark_group("day08_letter_at");
    for pos in [1_238u64, 1_000_000, 1_000_000_000_000_000_000] {
        group.bench_function(format!("pos_{pos}"), |b| {
            b.iter(|| day08::letter_at(black_box(seed), black_box(pos)))
        });
    }
    group.finish();
}

criterion_group!(benches, bench_day08);
criterion_main!(benches);
