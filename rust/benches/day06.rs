//! Criterion benchmarks for day 6. Run with `cargo bench --bench day06`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

advent_of_code::include_solution!(day06 = "../src/bin/06.rs");

fn bench_day06(c: &mut Criterion) {
    let input = advent_of_code::bench_input(6, None);
    let lights = day06::Lights::parse(&input).unwrap();
    let grid = day06::Grid::parse(&input).unwrap();
    // Both versions must agree before comparing their speed.
    let expected = day06::middle_naive(&lights);
    assert!(expected.is_some());
    assert_eq!(day06::middle(&grid), expected);
    assert_eq!(day06::part_one(&input), expected);

    let mut group = c.benchmark_group("day06");
    group.bench_function("parse_naive", |b| {
        b.iter(|| day06::Lights::parse(black_box(&input)))
    });
    group.bench_function("parse", |b| {
        b.iter(|| day06::Grid::parse(black_box(&input)))
    });
    advent_of_code::bench_fns!(group, &lights, day06::middle_naive);
    advent_of_code::bench_fns!(group, &grid, day06::middle);
    advent_of_code::bench_fns!(group, &input, day06::part_one_naive, day06::part_one,);

    // Part two (only on the real input: the example does not fit the real anchors).
    if day06::part_two_naive(&input).is_some() {
        let (anchors, target) = (&day06::ANCHORS, day06::TARGET);
        let expected = day06::locate_naive(&lights, anchors, target);
        assert!(expected.is_some());
        assert_eq!(day06::locate(&grid, anchors, target), expected);
        assert_eq!(day06::part_two(&input), day06::part_two_naive(&input));
        group.bench_function("locate_naive", |b| {
            b.iter(|| day06::locate_naive(black_box(&lights), anchors, target))
        });
        group.bench_function("unfold", |b| b.iter(|| black_box(&grid).unfold()));
        group.bench_function("locate", |b| {
            b.iter(|| day06::locate(black_box(&grid), anchors, target))
        });
        advent_of_code::bench_fns!(group, &input, day06::part_two_naive, day06::part_two,);
    }
    group.finish();
}

criterion_group!(benches, bench_day06);
criterion_main!(benches);
