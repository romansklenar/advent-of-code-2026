//! Criterion benchmarks for day 11. Run with `cargo bench --bench day11`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day11 = "../src/bin/11.rs");

fn bench_day11(c: &mut Criterion) {
    let input = advent_of_code::bench_input(11, None);
    // All versions must agree before comparing their speed.
    assert_eq!(day11::part_one(&input), day11::part_one_naive(&input));
    assert_eq!(day11::part_two(&input), day11::part_two_naive(&input));

    let mut group = c.benchmark_group("day11");
    advent_of_code::bench_fns!(
        group,
        &input,
        day11::parse,
        day11::parse_fast,
        day11::part_one_naive,
        day11::part_one,
        day11::part_two_naive,
        day11::part_two,
    );
    group.finish();
}

criterion_group!(benches, bench_day11);
criterion_main!(benches);
