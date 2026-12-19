//! Criterion benchmarks for day 9. Run with `cargo bench --bench day09`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day09 = "../src/bin/09.rs");

fn bench_day09(c: &mut Criterion) {
    let input = advent_of_code::bench_input(9, Some(3));
    // Both versions must agree before comparing their speed.
    // (`assert!` instead of `assert_eq!`, so a failure does not print an answer.)
    assert!(
        day09::part_one(&input) == day09::part_one_naive(&input),
        "part_one"
    );
    // Both inputs used here (the real one and example 3) have a single loop.
    assert!(
        day09::part_two(&input) == day09::part_two_naive(&input),
        "part_two"
    );

    let mut group = c.benchmark_group("day09");
    advent_of_code::bench_fns!(
        group,
        &input,
        day09::part_one_naive,
        day09::part_one,
        day09::part_two_naive,
        day09::part_two,
    );
    group.finish();
}

criterion_group!(benches, bench_day09);
criterion_main!(benches);
