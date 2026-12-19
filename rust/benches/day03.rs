//! Criterion benchmarks for day 3. Run with `cargo bench --bench day03`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day03 = "../src/bin/03.rs");

fn bench_day03(c: &mut Criterion) {
    let input = advent_of_code::bench_input(3, None);
    // Both versions must agree before comparing their speed (`assert!`, so a failure does not
    // print an answer).
    assert!(
        day03::part_one(&input) == day03::part_one_naive(&input),
        "part_one"
    );
    assert!(
        day03::part_two(&input) == day03::part_two_naive(&input),
        "part_two"
    );

    let mut group = c.benchmark_group("day03");
    group.bench_function("parse", |b| {
        b.iter(|| day03::Forest::parse(std::hint::black_box(&input)))
    });
    advent_of_code::bench_fns!(
        group,
        &input,
        day03::part_one_naive,
        day03::part_one,
        day03::part_two_naive,
        day03::part_two,
    );
    group.finish();
}

criterion_group!(benches, bench_day03);
criterion_main!(benches);
