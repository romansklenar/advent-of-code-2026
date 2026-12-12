//! Criterion benchmarks for day 7. Run with `cargo bench --bench day07`.
//! The solution file is compiled in as a module (see `benches/day01.rs`).

use criterion::{Criterion, criterion_group, criterion_main};
use std::hint::black_box;

advent_of_code::include_solution!(day07 = "../src/bin/07.rs");

fn bench_day07(c: &mut Criterion) {
    // The real input (gitignored); without it (e.g. in CI) the puzzle's example for part one
    // and our own `07-2.txt` for part two, the only example with an `X`.
    let input = advent_of_code::bench_input(7, None);
    // Both versions must agree before comparing their speed.
    let expected = day07::part_one_naive(&input);
    assert!(expected.is_some());
    assert_eq!(day07::part_one(&input), expected);
    let naive_rules = day07::parse_rules(&input).unwrap();
    let rules = day07::Rules::parse(&input).unwrap();
    let known = day07::resolve(&rules).unwrap();
    assert_eq!(day07::resolve_passes(&rules).unwrap(), known);
    assert_eq!(
        day07::resolve_all(&naive_rules).unwrap().len(),
        known.iter().flatten().count()
    );

    let mut group = c.benchmark_group("day07");
    group.bench_function("parse_naive", |b| {
        b.iter(|| day07::parse_rules(black_box(&input)))
    });
    group.bench_function("resolve_naive", |b| {
        b.iter(|| day07::resolve_all(black_box(&naive_rules)))
    });
    advent_of_code::bench_fns!(group, &input, day07::part_one_naive);
    group.bench_function("parse", |b| {
        b.iter(|| day07::Rules::parse(black_box(&input)))
    });
    advent_of_code::bench_fns!(group, &rules, day07::resolve_passes, day07::resolve,);
    advent_of_code::bench_fns!(group, &input, day07::part_one);

    // Part two: the same answer from all versions, and the same location for every name.
    let input = advent_of_code::bench_input(7, Some(2));
    let naive_rules = day07::parse_rules(&input).unwrap();
    let rules = day07::Rules::parse(&input).unwrap();
    let expected = day07::part_two_naive(&input);
    assert!(expected.is_some());
    assert_eq!(day07::part_two(&input), expected);
    let exact = day07::solve_linear(&rules).unwrap();
    assert_eq!(day07::solve_linear_ids(&rules).unwrap(), exact);
    let naive_exact = day07::solve_linear_naive(&naive_rules).unwrap();
    assert_eq!(naive_exact.len(), exact.iter().flatten().count());
    for (name, value) in rules.names.iter().zip(&exact) {
        assert_eq!(naive_exact.get(name), value.as_ref(), "{name}");
    }
    advent_of_code::bench_fns!(group, &naive_rules, day07::solve_linear_naive);
    advent_of_code::bench_fns!(group, &input, day07::part_two_naive);
    advent_of_code::bench_fns!(group, &rules, day07::solve_linear_ids, day07::solve_linear,);
    advent_of_code::bench_fns!(group, &input, day07::part_two);
    group.finish();
}

criterion_group!(benches, bench_day07);
criterion_main!(benches);
