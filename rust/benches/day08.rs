//! Criterion benchmarks for day 8. Run with `cargo bench --bench day08`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day08 = "../src/bin/08.rs");
use day08::best;

fn bench_day08(c: &mut Criterion) {
    let input = advent_of_code::bench_input(8, None);
    // Both versions must agree before comparing their speed (`assert!`, so a failure does not
    // print an answer).
    let expected = day08::part_one_naive(&input);
    assert!(
        expected.is_some() && day08::part_one(&input) == expected,
        "part_one"
    );
    let expected = day08::part_two_naive(&input);
    assert!(
        expected.is_some() && day08::part_two(&input) == expected,
        "part_two"
    );
    assert!(
        best::part_one_best(&input) == day08::part_one(&input),
        "part_one_best"
    );
    assert!(
        best::part_two_best(&input) == day08::part_two(&input),
        "part_two_best"
    );

    let mut group = c.benchmark_group("day08");
    advent_of_code::bench_fns!(
        group,
        &input,
        day08::part_one_naive,
        day08::part_one,
        best::part_one_best,
        day08::part_two,
        best::part_two_best,
    );
    // The naive part two still builds about 28 MB, so it gets a smaller sample.
    group.sample_size(10);
    advent_of_code::bench_fns!(group, &input, day08::part_two_naive);
    group.finish();
}

criterion_group!(benches, bench_day08);
criterion_main!(benches);
