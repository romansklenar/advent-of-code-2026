//! Criterion benchmarks for day 6. Run with `cargo bench --bench day06`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};

advent_of_code::include_solution!(day06 = "../src/bin/06.rs");
use day06::best;

fn bench_day06(c: &mut Criterion) {
    let input = advent_of_code::bench_input(6, None);
    // Both versions must agree before comparing their speed.
    let expected = day06::part_one_naive(&input);
    assert!(expected.is_some());
    assert!(day06::part_one(&input) == expected, "part_one");
    assert!(best::part_one_best(&input) == expected, "part_one_best");

    let mut group = c.benchmark_group("day06");
    advent_of_code::bench_fns!(
        group,
        &input,
        day06::part_one_naive,
        day06::part_one,
        best::part_one_best,
    );

    // Part two only on the real input: the example does not fit the real anchors.
    if day06::part_two_naive(&input).is_some() {
        assert!(
            day06::part_two(&input) == day06::part_two_naive(&input),
            "part_two"
        );
        assert!(
            best::part_two_best(&input) == day06::part_two(&input),
            "part_two_best"
        );
        advent_of_code::bench_fns!(
            group,
            &input,
            day06::part_two_naive,
            day06::part_two,
            best::part_two_best,
        );
    }
    group.finish();
}

criterion_group!(benches, bench_day06);
criterion_main!(benches);
