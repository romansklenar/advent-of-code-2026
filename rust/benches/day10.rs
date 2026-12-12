//! Criterion benchmarks for day 10. Run with `cargo bench --bench day10`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day10 = "../src/bin/10.rs");

fn bench_day10(c: &mut Criterion) {
    let input = advent_of_code::bench_input(10, None);
    // Without the real input (CI) `bench_input` falls back to this same example.
    let example = advent_of_code::template::read_file(
        "examples",
        advent_of_code::template::Day::new(10).unwrap(),
    );
    // All versions must agree before comparing their speed.
    assert_eq!(day10::part_one(&input), day10::part_one_naive(&input));
    assert_eq!(day10::part_two(&example), day10::part_two_naive(&example));
    assert_eq!(day10::part_two(&input), day10::part_two_ida(&input));

    let mut group = c.benchmark_group("day10");
    advent_of_code::bench_fns!(
        group,
        &input,
        day10::parse,
        day10::part_one_naive,
        day10::part_one,
        day10::part_two_ida,
        day10::part_two,
    );
    group.finish();

    // The naive BFS needs about a minute on the real input: compare on the example.
    let mut group = c.benchmark_group("day10_example");
    advent_of_code::bench_fns!(group, &example, day10::part_two_naive, day10::part_two);
    group.finish();
}

criterion_group!(benches, bench_day10);
criterion_main!(benches);
