//! Criterion benchmarks for day 11. Run with `cargo bench --bench day11`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day11 = "../src/bin/11.rs");
use day11::best;

fn bench_day11(c: &mut Criterion) {
    let input = advent_of_code::bench_input(11, None);
    // Both versions must agree before comparing their speed.
    assert!(
        day11::part_two(&input) == day11::part_two_naive(&input),
        "part_two differs from part_two_naive"
    );
    // The best part one computes in `i128`, the reference in `i64`. Part two's best variant is
    // the reference itself, so it is not measured twice.
    assert!(
        best::part_one_best(&input) == day11::part_one(&input).map(i128::from),
        "part_one_best"
    );

    let mut group = c.benchmark_group("day11");
    advent_of_code::bench_fns!(
        group,
        &input,
        day11::part_one,
        best::part_one_best,
        day11::part_two_naive,
        day11::part_two,
    );
    group.finish();
}

criterion_group!(benches, bench_day11);
criterion_main!(benches);
