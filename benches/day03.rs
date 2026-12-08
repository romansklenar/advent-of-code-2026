//! Criterion benchmarks for day 3. Run with `cargo bench --bench day03`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

advent_of_code::include_solution!(day03 = "../src/bin/03.rs");

fn bench_day03(c: &mut Criterion) {
    let input = advent_of_code::bench_input(3, None);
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
    advent_of_code::bench_fns!(
        group,
        &forest,
        day03::count_squares_naive,
        day03::count_squares,
        day03::count_squares_pairs,
    );
    advent_of_code::bench_fns!(group, &input, day03::part_one);
    advent_of_code::bench_fns!(
        group,
        &forest,
        day03::count_rotated_naive,
        day03::count_rotated_pairs,
        day03::count_rotated_masks,
    );
    advent_of_code::bench_fns!(group, &input, day03::part_two);
    group.finish();
}

criterion_group!(benches, bench_day03);
criterion_main!(benches);
