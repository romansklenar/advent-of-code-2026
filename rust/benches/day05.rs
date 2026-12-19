//! Criterion benchmarks for day 5. Run with `cargo bench --bench day05`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day05 = "../src/bin/05.rs");

fn bench_day05(c: &mut Criterion) {
    let input = advent_of_code::bench_input(5, None);
    // Both versions must agree before comparing their speed (`assert!`, so a failure does not
    // print an answer).
    assert!(
        day05::part_one(&input) == day05::part_one_naive(&input),
        "part_one"
    );
    assert!(
        day05::part_two(&input) == day05::part_two_naive(&input),
        "part_two"
    );

    let mut group = c.benchmark_group("day05");
    advent_of_code::bench_fns!(
        group,
        &input,
        day05::parse,
        day05::part_one_naive,
        day05::part_one,
        day05::part_two_naive,
        day05::part_two,
    );
    group.finish();
}

criterion_group!(benches, bench_day05);
criterion_main!(benches);
