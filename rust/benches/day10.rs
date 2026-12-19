//! Criterion benchmarks for day 10. Run with `cargo bench --bench day10`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day10 = "../src/bin/10.rs");
use day10::best;

fn bench_day10(c: &mut Criterion) {
    let input = advent_of_code::bench_input(10, None);
    // Without the real input (CI) `bench_input` falls back to this same example.
    let example = advent_of_code::template::read_file(
        "examples",
        advent_of_code::template::Day::new(10).unwrap(),
    );
    // The reference and the naive version must agree before comparing their speed. The naive
    // part two is an exponential BFS (about a minute on the real input): compare on the example.
    // (`assert!` instead of `assert_eq!`, so a failure does not print an answer.)
    assert!(
        day10::part_one(&input) == day10::part_one_naive(&input),
        "part_one"
    );
    assert!(
        day10::part_two(&example) == day10::part_two_naive(&example),
        "part_two"
    );
    assert!(
        best::part_one_best(&input) == day10::part_one(&input),
        "part_one_best"
    );
    assert!(
        best::part_two_best(&input) == day10::part_two(&input),
        "part_two_best"
    );

    let mut group = c.benchmark_group("day10");
    advent_of_code::bench_fns!(
        group,
        &input,
        day10::parse,
        day10::part_one_naive,
        day10::part_one,
        best::part_one_best,
        day10::part_two,
        best::part_two_best,
    );
    group.finish();

    let mut group = c.benchmark_group("day10_example");
    advent_of_code::bench_fns!(
        group,
        &example,
        day10::part_two_naive,
        day10::part_two,
        best::part_two_best,
    );
    group.finish();
}

criterion_group!(benches, bench_day10);
criterion_main!(benches);
