//! Criterion benchmarks for day 2. Run with `cargo bench --bench day02`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day02 = "../src/bin/02.rs");

fn bench_day02(c: &mut Criterion) {
    let input = advent_of_code::bench_input(2, None);
    // Both versions must agree before comparing their speed.
    assert_eq!(day02::part_one(&input), day02::part_one_naive(&input));
    let expected_two = day02::part_two_naive(&input);
    assert_eq!(day02::part_two_counts(&input), expected_two);
    assert_eq!(day02::part_two_histogram(&input), expected_two);
    assert_eq!(day02::part_two(&input), expected_two);

    let mut group = c.benchmark_group("day02");
    advent_of_code::bench_fns!(
        group,
        &input,
        day02::part_one_naive,
        day02::part_one,
        day02::part_two_naive,
        day02::part_two_counts,
        day02::color_counts,
        day02::part_two_histogram,
        day02::part_two,
    );
    group.finish();
}

criterion_group!(benches, bench_day02);
criterion_main!(benches);
