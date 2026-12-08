//! Criterion benchmarks for day 1. Run with `cargo bench --bench day01`.
//!
//! Solutions live in binaries (`src/bin/NN.rs`), which other crates cannot import, so
//! `include_solution!` compiles the solution file as a module of this bench instead, and
//! `bench_fns!` adds one benchmark per listed function (see `src/lib.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day01 = "../src/bin/01.rs");

fn bench_day01(c: &mut Criterion) {
    let input = advent_of_code::bench_input(1, None);

    // Only compare speeds of versions that give the same answer.
    assert_eq!(
        day01::part_one(&input),
        day01::part_one_naive(&input),
        "part_one"
    );
    let expected = day01::part_two_naive(&input);
    assert_eq!(day01::part_two(&input), expected, "part_two");
    assert_eq!(day01::part_two_sorted(&input), expected, "part_two_sorted");

    let mut group = c.benchmark_group("day01");
    advent_of_code::bench_fns!(
        group,
        &input,
        day01::parse_ids,
        day01::part_one_naive,
        day01::part_one,
        day01::part_two_naive,
        day01::part_two_sorted,
        day01::part_two,
    );
    group.finish();
}

criterion_group!(benches, bench_day01);
criterion_main!(benches);
