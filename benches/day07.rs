//! Criterion benchmarks for day 7. Run with `cargo bench --bench day07`.
//! The solution file is compiled in as a module via `#[path]` (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

#[path = "../src/bin/07.rs"]
#[allow(dead_code, unused_imports)] // `main`, `DAY` and the test module are unused here
mod day07;

/// The real input (gitignored); falls back to our own example when it is missing, e.g. in CI.
/// `07-2.txt`, not `07.txt`: the asserts below need both `SHOVEL` and `X`.
fn input() -> String {
    std::fs::read_to_string("data/inputs/07.txt")
        .ok()
        .filter(|text| !text.trim().is_empty())
        .unwrap_or_else(|| std::fs::read_to_string("data/examples/07-2.txt").unwrap())
}

fn bench_day07(c: &mut Criterion) {
    let input = input();
    // Both versions must agree before comparing their speed.
    let expected = day07::part_one_naive(&input);
    assert!(expected.is_some());
    assert_eq!(day07::part_one(&input), expected);
    let naive_rules = day07::parse_rules(&input).unwrap();
    let rules = day07::Rules::parse(&input).unwrap();
    let known = day07::resolve(&rules).unwrap();
    assert_eq!(day07::resolve_passes(&rules).unwrap(), known);
    assert_eq!(
        day07::resolve_all(&naive_rules).unwrap().len(),
        known.iter().flatten().count()
    );

    let mut group = c.benchmark_group("day07");
    group.bench_function("parse_naive", |b| {
        b.iter(|| day07::parse_rules(black_box(&input)))
    });
    group.bench_function("resolve_naive", |b| {
        b.iter(|| day07::resolve_all(black_box(&naive_rules)))
    });
    group.bench_function("part_one_naive", |b| {
        b.iter(|| day07::part_one_naive(black_box(&input)))
    });
    group.bench_function("parse", |b| {
        b.iter(|| day07::Rules::parse(black_box(&input)))
    });
    group.bench_function("resolve_passes", |b| {
        b.iter(|| day07::resolve_passes(black_box(&rules)))
    });
    group.bench_function("resolve", |b| b.iter(|| day07::resolve(black_box(&rules))));
    group.bench_function("part_one", |b| {
        b.iter(|| day07::part_one(black_box(&input)))
    });

    // Part two: the same answer from all versions, and the same location for every name.
    let expected = day07::part_two_naive(&input);
    assert!(expected.is_some());
    assert_eq!(day07::part_two(&input), expected);
    let exact = day07::solve_linear(&rules).unwrap();
    assert_eq!(day07::solve_linear_ids(&rules).unwrap(), exact);
    let naive_exact = day07::solve_linear_naive(&naive_rules).unwrap();
    assert_eq!(naive_exact.len(), exact.iter().flatten().count());
    for (name, value) in rules.names.iter().zip(&exact) {
        assert_eq!(naive_exact.get(name), value.as_ref(), "{name}");
    }
    group.bench_function("solve_linear_naive", |b| {
        b.iter(|| day07::solve_linear_naive(black_box(&naive_rules)))
    });
    group.bench_function("part_two_naive", |b| {
        b.iter(|| day07::part_two_naive(black_box(&input)))
    });
    group.bench_function("solve_linear_ids", |b| {
        b.iter(|| day07::solve_linear_ids(black_box(&rules)))
    });
    group.bench_function("solve_linear", |b| {
        b.iter(|| day07::solve_linear(black_box(&rules)))
    });
    group.bench_function("part_two", |b| {
        b.iter(|| day07::part_two(black_box(&input)))
    });
    group.finish();
}

criterion_group!(benches, bench_day07);
criterion_main!(benches);
