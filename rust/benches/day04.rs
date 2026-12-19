//! Criterion benchmarks for day 4. Run with `cargo bench --bench day04`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day04 = "../src/bin/04.rs");

fn bench_day04(c: &mut Criterion) {
    let input = advent_of_code::bench_input(4, None);
    // Both versions must agree before comparing their speed (`assert!`, so a failure does not
    // print an answer).
    assert!(
        day04::part_one(&input) == day04::part_one_naive(&input),
        "part_one"
    );
    assert!(
        day04::part_two(&input) == day04::part_two_naive(&input),
        "part_two"
    );

    let mut group = c.benchmark_group("day04");
    advent_of_code::bench_fns!(
        group,
        &input,
        day04::part_one_naive,
        day04::part_one,
        day04::part_two_naive,
        day04::part_two,
    );
    group.finish();
}

criterion_group!(benches, bench_day04);
criterion_main!(benches);
