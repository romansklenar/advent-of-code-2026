//! Criterion benchmarks for day 7. Run with `cargo bench --bench day07`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day07 = "../src/bin/07.rs");
use day07::best;

fn bench_day07(c: &mut Criterion) {
    // The real input (gitignored); without it (e.g. in CI) the puzzle's example for part one
    // and our own `07-2.txt` for part two, the only example with an `X`.
    let input = advent_of_code::bench_input(7, None);
    // All versions must agree before comparing their speed (`assert!`, so a failure does not
    // print an answer).
    let expected = day07::part_one_naive(&input);
    assert!(expected.is_some());
    assert!(day07::part_one(&input) == expected, "part_one");
    assert!(best::part_one_best(&input) == expected, "part_one_best");

    let mut group = c.benchmark_group("day07");
    advent_of_code::bench_fns!(
        group,
        &input,
        day07::part_one_naive,
        day07::part_one,
        best::part_one_best,
    );

    let input = advent_of_code::bench_input(7, Some(2));
    let expected = day07::part_two_naive(&input);
    assert!(expected.is_some());
    assert!(day07::part_two(&input) == expected, "part_two");
    assert!(best::part_two_best(&input) == expected, "part_two_best");
    advent_of_code::bench_fns!(
        group,
        &input,
        day07::part_two_naive,
        day07::part_two,
        best::part_two_best,
    );
    group.finish();
}

criterion_group!(benches, bench_day07);
criterion_main!(benches);
